#!/usr/bin/env bash
# =============================================================================
# run_gls.sh - Mo phong muc cong (gate-level simulation) netlist sky130
#   ./06_asic/gls/run_gls.sh <netlist.v> <thu_muc_ket_qua>
#
# TB: 02_verif/tb/tb_i2c_master.sv voi +define+GLS (chi dung cong va day
# SCL/SDA, khong doc tin hieu ben trong DUT), mo hinh chuan i2c_ref_model va
# monitor thoi gian M1 van chay day du. Cell: tools/sky130hd/sky130_fd_sc_hd.v
# + primitives.v, mo hinh chuc nang zero-delay (-DFUNCTIONAL).
#   - KHONG dung -DUNIT_DELAY=#1: dau ra flop doi dung thoi diem TB lay mau
#     (@(posedge clk); #1) -> race TB/DUT gia (da thu: T21 bao loi gia).
#   - Khac RTL 1 chu ky o vai cho la DUNG: sau clock stretching cua slave model,
#     SCL len TRUNG cạnh clk; tin hieu bat dong bo doi dung canh clk thi bo dong
#     bo 2 FF lay mau gia tri cu hay moi deu hop le; RTL va netlist giai "hoa"
#     theo thu tu su kien khac nhau. Vi vay tieu chi la CHUC NANG, khong la
#     trung tung chu ky; giao dich khong stretching trung tung canh voi RTL.
# Chay song song: seed 1 day du (T1..T21), seed 42 va 2026 +CORE_ONLY.
# Dat khi moi luot: ALL TESTS PASSED, REF_MODEL_PASSED, M1 0 loi.
# Ket qua: <thu_muc>/gls.md (GLS_PASSED / GLS_FAILED) + gls_*.log
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
cd "$ROOT"
NET="$(realpath -m "${1:?Can netlist}")"
OUT="$(realpath -m "${2:?Can thu muc ket qua}")"
LIBDIR="$(realpath -m "${LIBDIR:-../tools/sky130hd}")"
mkdir -p "$OUT"
TB=02_verif/tb
if ! iverilog -g2012 -DGLS -DFUNCTIONAL -s tb_i2c_master -o "$OUT/gls.vvp" \
     "$NET" "$LIBDIR/primitives.v" "$LIBDIR/sky130_fd_sc_hd.v" \
     $TB/i2c_slave_model.sv $TB/i2c_ref_model.sv $TB/tb_i2c_master.sv > "$OUT/gls_compile.log" 2>&1; then
  echo "FAIL bien dich GLS (xem gls_compile.log)"; echo "GLS_FAILED" > "$OUT/gls.md"; exit 1
fi

run() {  # ten | plusargs
  ( cd "$OUT" && vvp -n gls.vvp $2 +VCD=gls_$1.vcd ) > "$OUT/gls_$1.log" 2>&1
  rm -f "$OUT/gls_$1.vcd"
}
run seed1 "+SEED=1" &
run seed42_core "+SEED=42 +CORE_ONLY" &
run seed2026_core "+SEED=2026 +CORE_ONLY" &
wait

rc=0
{
  echo "# GLS - netlist sky130 (mo hinh chuc nang zero-delay)"
  echo
  echo "Netlist: \`$(realpath --relative-to="$ROOT" "$NET")\`"
  echo
  echo "| Luot | Ket qua TB | Mo hinh chuan (giao dich/huy/so sanh/sai) | Monitor M1 (loi) |"
  echo "|---|---|---|---|"
} > "$OUT/gls.md"
for r in seed1 seed42_core seed2026_core; do
  L="$OUT/gls_$r.log"
  tb=$(grep -oE "ALL TESTS PASSED \([0-9]+ kiem tra\)|FAILED: [0-9]+ / [0-9]+" "$L" | tail -1)
  ref=$(grep -oE "giao_dich=[0-9]+ huy_do_reset=[0-9]+ so_sanh=[0-9]+ sai=[0-9]+" "$L" | tail -1)
  m1=$(grep -oE "M1_TIMING .* errors=[0-9]+" "$L" | grep -oE "errors=[0-9]+" | cut -d= -f2 | awk '{s+=$1; n++} END{print (n==5) ? s : "?"}')
  ok=1
  grep -q "ALL TESTS PASSED" "$L" && grep -q "REF_MODEL_PASSED" "$L" || ok=0
  [ "$m1" = "0" ] || ok=0
  [ $ok -eq 1 ] && echo "PASS gls_$r : $tb, $ref" || { echo "FAIL gls_$r (xem gls_$r.log)"; rc=1; }
  echo "| $r | ${tb:-khong co} | ${ref:-khong co} | $m1 |" >> "$OUT/gls.md"
done
echo >> "$OUT/gls.md"
[ $rc -eq 0 ] && echo "GLS_PASSED" >> "$OUT/gls.md" || echo "GLS_FAILED" >> "$OUT/gls.md"
tail -1 "$OUT/gls.md"
exit $rc
