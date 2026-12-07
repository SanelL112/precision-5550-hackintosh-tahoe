#!/usr/bin/env ruby
# Switch macOS default audio input device back to "Built-in Microphone"
# so Bluetooth headphones stay in high-quality A2DP instead of dropping to 8 kHz HFP.

require "fiddle"
require "fiddle/import"

module CoreAudio
  extend Fiddle::Importer
  dlload "/System/Library/Frameworks/CoreAudio.framework/CoreAudio"
  extern "int AudioObjectGetPropertyDataSize(unsigned int, void*, unsigned int, void*, unsigned int*)"
  extern "int AudioObjectGetPropertyData(unsigned int, void*, unsigned int, void*, unsigned int*, void*)"
  extern "int AudioObjectSetPropertyData(unsigned int, void*, unsigned int, void*, unsigned int, void*)"
end

module CoreFoundation
  extend Fiddle::Importer
  dlload "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation"
  extern "int CFStringGetCString(void*, char*, long, unsigned int)"
  extern "void CFRelease(void*)"
end

def fourcc(str)
  str.unpack1("N")
end

K_AUDIO_OBJECT_SYSTEM_OBJECT = 1
K_SCOPE_GLOBAL = fourcc("glob")
K_SCOPE_INPUT  = fourcc("inpt")
K_ELEM_MAIN    = 0

def prop_addr(selector, scope = K_SCOPE_GLOBAL, elem = K_ELEM_MAIN)
  [fourcc(selector), scope, elem].pack("LLL")
end

size_buf = [0].pack("L")
addr_devs = prop_addr("dev#")
status = CoreAudio.AudioObjectGetPropertyDataSize(K_AUDIO_OBJECT_SYSTEM_OBJECT, addr_devs, 0, nil, size_buf)
abort "AudioObjectGetPropertyDataSize failed: #{status}" unless status == 0

bytes = size_buf.unpack1("L")
dev_buf = "\0" * bytes
status = CoreAudio.AudioObjectGetPropertyData(K_AUDIO_OBJECT_SYSTEM_OBJECT, addr_devs, 0, nil, size_buf, dev_buf)
abort "AudioObjectGetPropertyData(dev#) failed: #{status}" unless status == 0

devices = dev_buf.unpack("L*")
target_id = nil

devices.each do |dev_id|
  # Query input stream count ("stm#" in input scope)
  addr_stm = prop_addr("stm#", K_SCOPE_INPUT)
  stm_size = [0].pack("L")
  next unless CoreAudio.AudioObjectGetPropertyDataSize(dev_id, addr_stm, 0, nil, stm_size) == 0
  next if stm_size.unpack1("L") == 0

  # Query localized name ("lnam" in global scope -> CFStringRef)
  cf_ptr_buf = [0].pack("Q")
  cf_size = [cf_ptr_buf.bytesize].pack("L")
  addr_name = prop_addr("lnam")
  next unless CoreAudio.AudioObjectGetPropertyData(dev_id, addr_name, 0, nil, cf_size, cf_ptr_buf) == 0

  cf_ref = Fiddle::Pointer.new(cf_ptr_buf.unpack1("Q"))
  next if cf_ref.null?

  cstr = "\0" * 512
  ok = CoreFoundation.CFStringGetCString(cf_ref, cstr, cstr.bytesize, 0x08000100) # kCFStringEncodingUTF8
  CoreFoundation.CFRelease(cf_ref)
  next if ok == 0

  name = cstr.unpack1("Z*")
  puts "Found input device #{dev_id}: #{name}"
  if name == "Built-in Microphone"
    target_id = dev_id
    break
  end
end

abort "Built-in Microphone not found" unless target_id

id_buf = [target_id].pack("L")
addr_def_in = prop_addr("dIn ")
status = CoreAudio.AudioObjectSetPropertyData(
  K_AUDIO_OBJECT_SYSTEM_OBJECT,
  addr_def_in,
  0,
  nil,
  id_buf.bytesize,
  id_buf
)
abort "Failed to set default input device: #{status}" unless status == 0
puts "Default input set to Built-in Microphone (device #{target_id})."
