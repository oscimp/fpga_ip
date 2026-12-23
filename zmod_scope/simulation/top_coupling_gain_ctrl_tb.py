import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge

CLK_PERIOD_NS = 10

# Must match the STATE_DURATION_NS/SYS_CLK_FREQ generics the Makefile overrides.
DELAY_CYCLES = 10
HIZ         = 0b00
LOW         = 0b01
HIGH        = 0b10

RELAY_PORTS = ("sc1_gain_o", "sc2_gain_o", "sc1_ac_o", "sc2_ac_o")

def driven_relay(dut):
    """Return (name, value) of the one relay port driven non-HIZ, or (None, None)."""
    driven = [
        (name, int(getattr(dut, name).value))
        for name in RELAY_PORTS
        if int(getattr(dut, name).value) != HIZ
    ]
    assert len(driven) <= 1, f"several relays driven at once: {driven}"
    return driven[0] if driven else (None, None)

async def init_dut(dut):
    dut.rst_i.value       = 1
    dut.update_i.value    = 0
    dut.gain_sc1_i.value  = 0
    dut.gain_sc2_i.value  = 0
    dut.ac_dc_sc1_i.value = 0
    dut.ac_dc_sc2_i.value = 0
    cocotb.start_soon(Clock(dut.clk_i, CLK_PERIOD_NS, unit="ns").start())
    await ClockCycles(dut.clk_i, 3)

async def release_reset(dut):
    await FallingEdge(dut.clk_i)
    dut.rst_i.value = 0

async def wait_ready(dut, timeout_cycles=1000):
    for _ in range(timeout_cycles):
        await FallingEdge(dut.clk_i)
        if dut.ready_o.value == 1:
            return
    assert False, "ready_o never asserted"

async def expect_pulse(dut, name, level):
    expected_com = LOW if level == HIGH else HIGH
    for cycle in range(DELAY_CYCLES):
        rel_name, rel_val = driven_relay(dut)
        assert rel_name == name, f"{name}: cycle {cycle}: expected driven, got {rel_name}"
        assert rel_val == level, f"{name}: cycle {cycle}: level {rel_val:02b} != {level:02b}"
        com = int(dut.com_sc_o.value)
        assert com == expected_com,    f"{name}: cycle {cycle}: COM={com:02b}, expected {expected_com:02b}"
        assert dut.ready_o.value == 0, f"{name}: cycle {cycle}: ready asserted while driven"
        await FallingEdge(dut.clk_i)

    rel_name, _ = driven_relay(dut)
    assert rel_name is None, f"{name}: still driven after {DELAY_CYCLES} cycles"
    assert int(dut.com_sc_o.value) == HIZ, f"{name}: COM not released after pulse"

async def run_sequence(dut, gain_sc1, gain_sc2, ac_dc_sc1, ac_dc_sc2):
    order = (
        ("sc1_gain_o", HIGH if gain_sc1  else LOW),
        ("sc2_gain_o", HIGH if gain_sc2  else LOW),
        ("sc1_ac_o",   HIGH if ac_dc_sc1 else LOW),
        ("sc2_ac_o",   HIGH if ac_dc_sc2 else LOW),
    )
    for name, level in order:
        for _ in range(DELAY_CYCLES * 2 + 5):
            rel_name, _ = driven_relay(dut)
            if rel_name == name:
                break
            await FallingEdge(dut.clk_i)
        else:
            assert False, f"{name} was never driven"
        await expect_pulse(dut, name, level)

@cocotb.test()
async def power_up_sequence(dut):
    await init_dut(dut)
    dut.gain_sc1_i.value  = 1
    dut.ac_dc_sc1_i.value = 1
    await release_reset(dut)

    await run_sequence(dut, gain_sc1=1, gain_sc2=0, ac_dc_sc1=1, ac_dc_sc2=0)
    await wait_ready(dut)

@cocotb.test()
async def idle_until_update(dut):
    await init_dut(dut)
    await release_reset(dut)
    await run_sequence(dut, 0, 0, 0, 0)
    await wait_ready(dut)

    # Change a request input without update_i: nothing should move.
    dut.ac_dc_sc2_i.value = 1
    await ClockCycles(dut.clk_i, DELAY_CYCLES * 5)
    assert dut.ready_o.value == 1, "sequence restarted without update_i"
    rel_name, _ = driven_relay(dut)
    assert rel_name is None, "a relay moved without update_i"

    # Commit: update_i held for one cycle, the full sequence replays.
    await FallingEdge(dut.clk_i)
    dut.update_i.value = 1
    await FallingEdge(dut.clk_i)
    dut.update_i.value = 0
    assert dut.ready_o.value == 0, "ready_o did not drop on update_i"

    await run_sequence(dut, 0, 0, 0, 1)
    await wait_ready(dut)
