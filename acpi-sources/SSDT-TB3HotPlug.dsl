/*
 * Intel ACPI Component Architecture
 * AML/ASL+ Disassembler version 20260930 (64-bit version)
 * Copyright (c) 2000 - 2026 Intel Corporation
 * 
 * Disassembling to symbolic ASL+ operators
 *
 * Disassembly of SSDT-TB3HotPlug.aml
 *
 * Original Table Header:
 *     Signature        "SSDT"
 *     Length           0x000000B7 (183)
 *     Revision         0x02
 *     Checksum         0xC4
 *     OEM ID           "Hack"
 *     OEM Table ID     "HotPlug"
 *     OEM Revision     0x00000000 (0)
 *     Compiler ID      "INTL"
 *     Compiler Version 0x20200925 (538970405)
 */
DefinitionBlock ("", "SSDT", 2, "Hack", "HotPlug", 0x00000000)
{
    External (_GPE.XTFY, MethodObj)    // 2 Arguments
    External (_SB_.PCI0.RP01.UPSB.DSB0.NHI0, DeviceObj)

    Scope (_GPE)
    {
        Method (NTFY, 2, Serialized)
        {
            If (_OSI ("Darwin"))
            {
                Switch (ToInteger (Arg0))
                {
                    Case (One)
                    {
                        Notify (\_SB.PCI0.RP01.UPSB.DSB0.NHI0, Zero) // Bus Check
                    }

                }

                Return (\_GPE.XTFY (Arg0, Arg1))
            }

            Return (Zero)
        }
    }
}

