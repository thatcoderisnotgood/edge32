import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge


EXPECTED_TRACE = {
    0x0000000C: 0x0220C233,
    0x00000010: 0x0220E2B3,
    0x00000014: 0x00000313,
    0x0000001C: 0x0260E433,
    0x00000020: 0x00000013,
}


@cocotb.test()
async def test_rv32im_smoke_self_checking(dut):
    """Self-checking CocoTB test for rv32im_top (reset, faults, stall hold, golden PC->INSTR)."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    # Active-low reset
    dut.rst_n.value = 0
    for cycle in range(5):
        await RisingEdge(dut.clk)
        assert int(dut.pc_out.value) == 0x00000000, (
            f"Cycle {cycle}: expected PC=0x0 during reset, got {hex(int(dut.pc_out.value))}"
        )
        assert int(dut.muldiv_busy.value) == 0, (
            f"Cycle {cycle}: muldiv_busy must be 0 during reset"
        )

    # Release reset
    dut.rst_n.value = 1
    seen = {pc: False for pc in EXPECTED_TRACE}
    muldiv_busy_seen = False
    prev_pc = 0
    prev_busy = 0

    for cycle in range(5, 100):
        await RisingEdge(dut.clk)
        pc = int(dut.pc_out.value)
        instr = int(dut.instr_out.value)
        busy = int(dut.muldiv_busy.value)

        # Zero-fault invariants
        assert int(dut.illegal_instr.value) == 0, f"Illegal instruction at PC={hex(pc)}"
        assert int(dut.misaligned.value) == 0, f"Misaligned access at PC={hex(pc)}"

        # M-extension stall hold assertion
        if prev_busy and busy:
            assert pc == prev_pc, (
                f"PC changed during muldiv stall: prev={hex(prev_pc)} curr={hex(pc)}"
            )
        if busy:
            muldiv_busy_seen = True

        # Golden PC -> INSTR checkpoints
        if pc in EXPECTED_TRACE:
            exp = EXPECTED_TRACE[pc]
            assert instr == exp, (
                f"Instruction mismatch at PC={hex(pc)}: expected {hex(exp)}, got {hex(instr)}"
            )
            seen[pc] = True

        prev_pc = pc
        prev_busy = busy

    assert muldiv_busy_seen, "M-extension muldiv_busy was never asserted!"
    for pc, hit in seen.items():
        assert hit, f"Checkpoint PC={hex(pc)} was never reached!"

    dut._log.info("[PASS] All CocoTB assertions passed (reset, faults, stall hold, golden trace).")
