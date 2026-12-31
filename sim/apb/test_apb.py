import random
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge


async def apb_write(dut, addr, data, strb=0xF):
    # SETUP phase: PSEL=1, PENABLE=0
    dut.PSEL.value = 1
    dut.PENABLE.value = 0
    dut.PWRITE.value = 1
    dut.PADDR.value = addr
    dut.PWDATA.value = data
    dut.PSTRB.value = strb
    await RisingEdge(dut.PCLK)

    # ACCESS phase: PSEL=1, PENABLE=1
    dut.PENABLE.value = 1
    await RisingEdge(dut.PCLK)
    err = int(dut.PSLVERR.value)

    # Return to IDLE
    dut.PSEL.value = 0
    dut.PENABLE.value = 0
    dut.PWRITE.value = 0
    return err


async def apb_read(dut, addr):
    # SETUP phase
    dut.PSEL.value = 1
    dut.PENABLE.value = 0
    dut.PWRITE.value = 0
    dut.PADDR.value = addr
    await RisingEdge(dut.PCLK)

    # ACCESS phase
    dut.PENABLE.value = 1
    await RisingEdge(dut.PCLK)
    data = int(dut.PRDATA.value)
    err = int(dut.PSLVERR.value)

    # Return to IDLE
    dut.PSEL.value = 0
    dut.PENABLE.value = 0
    return data, err


@cocotb.test()
async def test_apb_reg_slave(dut):
    """Self-checking APB4 test: reset, R/W, PSTRB byte masking, RO & bad-addr PSLVERR, randomized stress."""
    cocotb.start_soon(Clock(dut.PCLK, 10, units="ns").start())

    # Reset
    dut.PRESETn.value = 0
    dut.PSEL.value = 0
    dut.PENABLE.value = 0
    dut.PWRITE.value = 0
    dut.PADDR.value = 0
    dut.PWDATA.value = 0
    dut.PSTRB.value = 0xF
    for _ in range(3):
        await RisingEdge(dut.PCLK)
    dut.PRESETn.value = 1
    await RisingEdge(dut.PCLK)

    # 1. Check default RO STATUS register
    val, err = await apb_read(dut, 0x04)
    assert err == 0 and val == 0xA5, f"STATUS reset mismatch: val={hex(val)}, err={err}"

    # 2. Write & read back CTRL (0x00)
    err = await apb_write(dut, 0x00, 0x12345678, strb=0xF)
    assert err == 0
    val, err = await apb_read(dut, 0x00)
    assert err == 0 and val == 0x12345678, f"CTRL R/W mismatch: {hex(val)}"

    # 3. Byte-strobe test (update only lowest byte)
    err = await apb_write(dut, 0x00, 0x000000FF, strb=0x1)
    assert err == 0
    val, err = await apb_read(dut, 0x00)
    assert err == 0 and val == 0x123456FF, f"PSTRB mismatch: {hex(val)}"

    # 4. Write to RO STATUS must trigger PSLVERR=1 and leave register unchanged
    err = await apb_write(dut, 0x04, 0xBAD0BEEF, strb=0xF)
    assert err == 1, "Expected PSLVERR=1 on write to RO STATUS register!"
    val, err = await apb_read(dut, 0x04)
    assert err == 0 and val == 0xA5, f"RO STATUS corrupted: {hex(val)}"

    # 5. Unmapped address must trigger PSLVERR=1
    _, err = await apb_read(dut, 0x20)
    assert err == 1, "Expected PSLVERR=1 on unmapped read address!"

    # 6. Randomized stress on DATA_IN (0x08) and DATA_OUT (0x0C)
    for _ in range(20):
        addr = random.choice([0x08, 0x0C])
        data = random.randint(0, 0xFFFFFFFF)
        assert await apb_write(dut, addr, data, strb=0xF) == 0
        got, err = await apb_read(dut, addr)
        assert err == 0 and got == data, f"Random mismatch at {hex(addr)}: exp={hex(data)}, got={hex(got)}"

    dut._log.info("[PASS] All APB4 register slave tests passed (R/W, PSTRB, PSLVERR, 20x random)!")
