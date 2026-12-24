// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a MIT-style license that can be found
// in the LICENSE file.

import expect show *
import quiic_scmd show *
import serial

main:
  test-status
  test-inversion
  test-bridging

STATUS-1 ::= 0x77

test-status:
  device := FakeDevice
  values := device.registers.values
  driver := Scmd device

  { 0x00: false, 0x01: true, 0x03: true, 0xFF: false }.do: | status ready |
    values[STATUS-1] = status
    expect-equals ready driver.ready

  { 0x00: false, 0x01: false, 0x02: true, 0x04: true, 0x08: true, 0x0F: true }.do: | status busy |
    values[STATUS-1] = status
    expect-equals busy driver.busy

test-inversion:
  34.repeat: | motor |
    device := FakeDevice
    driver := Scmd device
    // The master has a register for each of its two motors.
    register := motor < 2 ? 0x12 + motor : 0x50 + (motor - 2) / 8
    bit := motor < 2 ? 0 : (motor - 2) % 8

    driver.set_inversion_mode --motor=motor Scmd.POLARITY_INVERTED
    expect-structural-equals { register: 1 << bit } device.registers.values
    driver.set_inversion_mode --motor=motor Scmd.POLARITY_NORMAL
    expect-structural-equals { register: 0 } device.registers.values

  // The other bits aren't changed.
  device := FakeDevice
  driver := Scmd device
  device.registers.values[0x50] = 0b1010_1010
  driver.set_inversion_mode --motor=2 Scmd.POLARITY_INVERTED
  expect-equals 0b1010_1011 device.registers.values[0x50]
  driver.set_inversion_mode --motor=3 Scmd.POLARITY_NORMAL
  expect-equals 0b1010_1001 device.registers.values[0x50]

test-bridging:
  17.repeat: | n |
    device := FakeDevice
    driver := Scmd device
    register := n == 0 ? 0x14 : 0x54 + (n - 1) / 8
    bit := n == 0 ? 0 : (n - 1) % 8

    driver.set_bridging_mode --driver=n --on
    expect-structural-equals { register: 1 << bit } device.registers.values
    driver.set_bridging_mode --driver=n --off
    expect-structural-equals { register: 0 } device.registers.values

class FakeRegisters extends serial.Registers:
  values/Map ::= {:}

  read-bytes register/int count/int -> ByteArray:
    return ByteArray count: values.get (register + it) --if-absent=: 0

  read-bytes register/int count/int [failure] -> ByteArray:
    return read-bytes register count

  write-bytes register/int bytes/ByteArray -> none:
    bytes.size.repeat: values[register + it] = bytes[it]

class FakeDevice implements serial.Device:
  registers/FakeRegisters ::= FakeRegisters
  read amount/int -> ByteArray: unreachable
  write bytes/ByteArray -> none: unreachable
