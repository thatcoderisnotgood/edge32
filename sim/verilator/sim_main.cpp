#include <sstream>
#include "Vrv32im_top.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include <iostream>
#include <iomanip>
#include <cstdint>
#include <map>

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    Vrv32im_top* top = new Vrv32im_top;
    VerilatedVcdC* tfp = new VerilatedVcdC;

    top->trace(tfp, 99);
    tfp->open("waveform.vcd");

    // Expected (PC -> Instruction) checkpoints from rv32im_smoke.hex
    std::map<uint32_t, uint32_t> expected_trace = {
        {0x0000000C, 0x0220C233},
        {0x00000010, 0x0220E2B3},
        {0x00000014, 0x00000313},
        {0x0000001C, 0x0260E433},
        {0x00000020, 0x00000013}
    };
    std::map<uint32_t, bool> seen_checkpoint;
    for (const auto& kv : expected_trace) seen_checkpoint[kv.first] = false;

    // Initialize inputs (active-low reset)
    top->clk = 0;
    top->rst_n = 0;

    vluint64_t sim_time = 0;
    const vluint64_t max_cycles = 100;
    int checks_passed = 0;
    int checks_failed = 0;
    bool muldiv_busy_seen = false;
    uint32_t prev_pc = 0;
    bool prev_busy = false;

    auto check = [&](bool cond, const std::string& msg) {
        if (cond) {
            checks_passed++;
        } else {
            checks_failed++;
            std::cerr << "[ASSERT FAIL] " << msg << "\n";
        }
    };

    std::cout << "[SIM] Starting self-checking rv32im_top verification...\n";

    for (vluint64_t cycle = 0; cycle < max_cycles; ++cycle) {
        if (cycle == 5) {
            top->rst_n = 1;
            std::cout << "[SIM] Reset released at cycle " << cycle << "\n";
        }

        // Rising edge
        top->clk = 1;
        top->eval();
        tfp->dump(sim_time++);

        uint32_t pc = top->pc_out;
        uint32_t instr = top->instr_out;
        bool busy = top->muldiv_busy;

        // 1. Reset assertions
        if (cycle < 5) {
            check(pc == 0x00000000, "Cycle " + std::to_string(cycle) + ": PC must be 0 during reset");
            check(!busy, "Cycle " + std::to_string(cycle) + ": muldiv_busy must be 0 during reset");
        } else {
            // 2. Zero-fault invariants
            check(!top->illegal_instr, "Illegal instruction at PC=0x" + std::to_string(pc));
            check(!top->misaligned, "Misaligned access at PC=0x" + std::to_string(pc));

            // 3. M-extension stall hold assertion
            if (prev_busy && busy) {
                check(pc == prev_pc, "PC changed while muldiv_busy stayed asserted!");
            }
            if (busy) muldiv_busy_seen = true;

            // 4. Golden PC -> Instruction checkpoint assertions
            auto it = expected_trace.find(pc);
            if (it != expected_trace.end()) {
                check(instr == it->second, "Instruction mismatch at PC=0x" + std::to_string(pc));
                seen_checkpoint[pc] = true;
            }
        }

        prev_pc = pc;
        prev_busy = busy;

        // Falling edge
        top->clk = 0;
        top->eval();
        tfp->dump(sim_time++);
    }

    // 5. Coverage / liveness assertions
    check(muldiv_busy_seen, "M-extension muldiv_busy was never triggered during smoke test!");
    for (const auto& kv : seen_checkpoint) {
        std::ostringstream oss;
        oss << "Checkpoint PC=0x" << std::hex << std::setw(8) << std::setfill('0') << kv.first << " was never reached";
        check(kv.second, oss.str());
    }

    tfp->close();
    delete top;
    delete tfp;

    std::cout << "\n========================================\n";
    std::cout << "  SELF-CHECK SUMMARY (rv32im_top)\n";
    std::cout << "  Checks Passed : " << checks_passed << "\n";
    std::cout << "  Checks Failed : " << checks_failed << "\n";
    std::cout << "  Waveform      : waveform.vcd\n";
    std::cout << "========================================\n";

    if (checks_failed == 0) {
        std::cout << "[PASS] All self-checking assertions passed.\n";
        return 0;
    } else {
        std::cerr << "[FAIL] Verification failed with " << checks_failed << " error(s).\n";
        return 1;
    }
}
