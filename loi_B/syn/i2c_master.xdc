# ============================================================================
# Constraints for out-of-context synthesis of i2c_master_top (Artix-7,
# xc7a35tcpg236-1). Only the 100 MHz PCLK clock is constrained (front-end
# project: no pin assignment, no I/O standards).
# ============================================================================
create_clock -name PCLK -period 10.000 [get_ports PCLK]

# scl_i / sda_i are asynchronous to PCLK and go through a 2-FF synchronizer
set_false_path -from [get_ports {scl_i sda_i}]
