TARGET = peripheral_max7219
TOP_TB = peripheral_max7219_TB

RTL = TX_SPI.v SECUENCIADOR.v BIT_TICK_GEN.v peripheral_max7219.v
TB = ../simulaciones/testbench/$(TOP_TB).v

BUILD = build
GOWIN_CELLS = $(shell yosys-config --datdir/gowin/cells_sim.v)

.PHONY: all sim sim_post_syn synth waves clean

all: sim

sim:
	mkdir -p $(BUILD)/funcional
	iverilog -g2012 -s $(TOP_TB) -o $(BUILD)/funcional/sim.out $(TB) $(RTL)
	cd $(BUILD)/funcional && vvp sim.out

synth:
	mkdir -p $(BUILD)/post_sintesis
	yosys -l $(BUILD)/post_sintesis/synth.log -p 'read_verilog $(RTL); synth_gowin -top $(TARGET); check -assert; stat; write_verilog -noattr $(BUILD)/post_sintesis/$(TARGET)_synth.v'

sim_post_syn: synth
	iverilog -g2012 -s $(TOP_TB) -o $(BUILD)/post_sintesis/sim.out $(TB) $(BUILD)/post_sintesis/$(TARGET)_synth.v $(GOWIN_CELLS)
	cd $(BUILD)/post_sintesis && vvp sim.out

waves:
	gtkwave $(BUILD)/funcional/$(TOP_TB).vcd

clean:
	rm -rf $(BUILD)
