# Functional coverage

Gop tu 7 log: ip_seed1, ip_seed2026, ip_seed42, probe_param, probe_reset, probe_stretch, cov_extra

**Tong: 77/77 bin = 100.0 %**  |  cung chuyen khong hop le: 0

| Nhom | Phu | Ty le |
|---|---|---|
| ST | 10/10 | 100 % |
| TR | 15/15 | 100 % |
| TX | 4/4 | 100 % |
| NB | 12/12 | 100 % |
| NACK | 7/7 | 100 % |
| STR | 9/9 | 100 % |
| RST | 9/9 | 100 % |
| MISC | 3/3 | 100 % |
| DW | 4/4 | 100 % |
| DR | 4/4 | 100 % |

## Chi tiet tung bin

| Bin | So lan | Dong gop tu |
|---|---|---|
| ST_IDLE | 436122 | ip_seed1:4601, ip_seed2026:4601, ip_seed42:4601, probe_param:125034, probe_reset:12005, probe_stretch:284720, cov_extra:560 |
| ST_START | 559678 | ip_seed1:177000, ip_seed2026:177000, ip_seed42:177000, probe_param:9108, probe_reset:3000, probe_stretch:16192, cov_extra:378 |
| ST_ADDR | 4833084 | ip_seed1:1397590, ip_seed2026:1397590, ip_seed42:1397590, probe_param:73296, probe_reset:24048, probe_stretch:539212, cov_extra:3758 |
| ST_ADDR_ACK | 552028 | ip_seed1:174348, ip_seed2026:174348, ip_seed42:174348, probe_param:9162, probe_reset:3006, probe_stretch:16288, cov_extra:528 |
| ST_WRITE | 24481869 | ip_seed1:8042525, ip_seed2026:7938317, ip_seed42:7986413, probe_param:38636, probe_stretch:474060, cov_extra:1918 |
| ST_WRITE_ACK | 3004486 | ip_seed1:1004004, ip_seed2026:990978, ip_seed42:996990, probe_param:4072, probe_stretch:8144, cov_extra:298 |
| ST_READ | 23145560 | ip_seed1:7570102, ip_seed2026:7465894, ip_seed42:7513990, probe_param:38636, probe_reset:14528, probe_stretch:539212, cov_extra:3198 |
| ST_READ_ACK | 2839444 | ip_seed1:945888, ip_seed2026:932862, ip_seed42:938874, probe_param:4072, probe_reset:1002, probe_stretch:16288, cov_extra:458 |
| ST_STOP | 675459 | ip_seed1:148793, ip_seed2026:148793, ip_seed42:148793, probe_param:15222, probe_reset:1002, probe_stretch:212598, cov_extra:258 |
| ST_RESTART | 294048 | ip_seed1:27054, ip_seed2026:27054, ip_seed42:27054, probe_stretch:212598, cov_extra:288 |
| TR_IDLE>START | 525 | ip_seed1:148, ip_seed2026:148, ip_seed42:148, probe_param:27, probe_reset:3, probe_stretch:24, cov_extra:27 |
| TR_START>ADDR | 650 | ip_seed1:175, ip_seed2026:175, ip_seed42:175, probe_param:27, probe_reset:3, probe_stretch:48, cov_extra:47 |
| TR_ADDR>ADDR_ACK | 646 | ip_seed1:174, ip_seed2026:174, ip_seed42:174, probe_param:27, probe_reset:3, probe_stretch:48, cov_extra:46 |
| TR_ADDR_ACK>WRITE | 363 | ip_seed1:101, ip_seed2026:101, ip_seed42:101, probe_param:12, probe_stretch:24, cov_extra:24 |
| TR_ADDR_ACK>READ | 267 | ip_seed1:69, ip_seed2026:69, ip_seed42:69, probe_param:12, probe_reset:3, probe_stretch:24, cov_extra:21 |
| TR_ADDR_ACK>STOP | 15 | ip_seed1:4, ip_seed2026:4, ip_seed42:4, probe_param:3 |
| TR_WRITE>WRITE_ACK | 3045 | ip_seed1:1002, ip_seed2026:989, ip_seed42:995, probe_param:12, probe_stretch:24, cov_extra:23 |
| TR_WRITE_ACK>WRITE | 2683 | ip_seed1:901, ip_seed2026:888, ip_seed42:894 |
| TR_WRITE_ACK>STOP | 234 | ip_seed1:74, ip_seed2026:74, ip_seed42:74, probe_param:12 |
| TR_WRITE_ACK>RESTART | 127 | ip_seed1:27, ip_seed2026:27, ip_seed42:27, probe_stretch:24, cov_extra:22 |
| TR_RESTART>START | 126 | ip_seed1:27, ip_seed2026:27, ip_seed42:27, probe_stretch:24, cov_extra:21 |
| TR_READ>READ_ACK | 2912 | ip_seed1:944, ip_seed2026:931, ip_seed42:937, probe_param:12, probe_reset:1, probe_stretch:48, cov_extra:39 |
| TR_READ_ACK>READ | 2648 | ip_seed1:875, ip_seed2026:862, ip_seed42:868, probe_stretch:24, cov_extra:19 |
| TR_READ_ACK>STOP | 263 | ip_seed1:69, ip_seed2026:69, ip_seed42:69, probe_param:12, probe_reset:1, probe_stretch:24, cov_extra:19 |
| TR_STOP>IDLE | 510 | ip_seed1:147, ip_seed2026:147, ip_seed42:147, probe_param:27, probe_stretch:24, cov_extra:18 |
| TX_GHI_TRUC_TIEP | 162 | ip_seed1:50, ip_seed2026:50, ip_seed42:50, probe_param:12 |
| TX_GHI_THANH_GHI | 78 | ip_seed1:26, ip_seed2026:26, ip_seed42:26 |
| TX_DOC_TRUC_TIEP | 150 | ip_seed1:44, ip_seed2026:44, ip_seed42:44, probe_param:15, probe_reset:3 |
| TX_DOC_THANH_GHI | 135 | ip_seed1:28, ip_seed2026:28, ip_seed42:28, probe_stretch:24, cov_extra:27 |
| NB_GHI_0 | 27 | ip_seed1:9, ip_seed2026:9, ip_seed42:9 |
| NB_GHI_1 | 129 | ip_seed1:39, ip_seed2026:39, ip_seed42:39, probe_param:12 |
| NB_GHI_2 | 28 | ip_seed1:9, ip_seed2026:10, ip_seed42:9 |
| NB_GHI_3-15 | 47 | ip_seed1:16, ip_seed2026:15, ip_seed42:16 |
| NB_GHI_16-254 | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| NB_GHI_255 | 6 | ip_seed1:2, ip_seed2026:2, ip_seed42:2 |
| NB_DOC_0 | 24 | ip_seed1:8, ip_seed2026:8, ip_seed42:8 |
| NB_DOC_1 | 126 | ip_seed1:36, ip_seed2026:36, ip_seed42:36, probe_param:15, probe_reset:3 |
| NB_DOC_2 | 79 | ip_seed1:9, ip_seed2026:10, ip_seed42:9, probe_stretch:24, cov_extra:27 |
| NB_DOC_3-15 | 47 | ip_seed1:16, ip_seed2026:15, ip_seed42:16 |
| NB_DOC_16-254 | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| NB_DOC_255 | 6 | ip_seed1:2, ip_seed2026:2, ip_seed42:2 |
| NACK_DIA_CHI_GHI | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| NACK_DIA_CHI_DOC | 6 | ip_seed1:1, ip_seed2026:1, ip_seed42:1, probe_param:3 |
| NACK_DIA_CHI_CO_THANH_GHI | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| NACK_BYTE_THANH_GHI | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| NACK_DU_LIEU_GIUA | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| NACK_DU_LIEU_CUOI | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| NACK_DIA_CHI_DOC_SAU_SR | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| STR_START | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| STR_ADDR | 7 | probe_stretch:6, cov_extra:1 |
| STR_ADDR_ACK | 1 | cov_extra:1 |
| STR_WRITE | 36 | ip_seed1:7, ip_seed2026:7, ip_seed42:7, probe_param:8, probe_stretch:6, cov_extra:1 |
| STR_WRITE_ACK | 1 | cov_extra:1 |
| STR_READ | 21 | ip_seed1:2, ip_seed2026:2, ip_seed42:2, probe_param:8, probe_stretch:6, cov_extra:1 |
| STR_READ_ACK | 1 | cov_extra:1 |
| STR_STOP | 15 | ip_seed1:1, ip_seed2026:1, ip_seed42:1, probe_param:8, probe_stretch:3, cov_extra:1 |
| STR_RESTART | 4 | probe_stretch:3, cov_extra:1 |
| RST_START | 1 | cov_extra:1 |
| RST_ADDR | 4 | ip_seed1:1, ip_seed2026:1, ip_seed42:1, cov_extra:1 |
| RST_ADDR_ACK | 1 | cov_extra:1 |
| RST_WRITE | 1 | cov_extra:1 |
| RST_WRITE_ACK | 1 | cov_extra:1 |
| RST_READ | 3 | probe_reset:2, cov_extra:1 |
| RST_READ_ACK | 1 | cov_extra:1 |
| RST_STOP | 1 | cov_extra:1 |
| RST_RESTART | 1 | cov_extra:1 |
| MISC_START_KHI_BUSY_BI_BO_QUA | 3 | ip_seed1:1, ip_seed2026:1, ip_seed42:1 |
| MISC_ACK_ERR_GIU_KHI_RANH | 114132 | ip_seed1:1028, ip_seed2026:1028, ip_seed42:1028, probe_param:111048 |
| MISC_START_XOA_ACK_ERR | 21 | ip_seed1:7, ip_seed2026:7, ip_seed42:7 |
| DW_00 | 88 | ip_seed1:29, ip_seed2026:28, ip_seed42:28, probe_param:3 |
| DW_FF | 88 | ip_seed1:29, ip_seed2026:28, ip_seed42:28, probe_param:3 |
| DW_55 | 85 | ip_seed1:28, ip_seed2026:27, ip_seed42:27, probe_param:3 |
| DW_AA | 84 | ip_seed1:27, ip_seed2026:27, ip_seed42:27, probe_param:3 |
| DR_00 | 89 | ip_seed1:29, ip_seed2026:28, ip_seed42:28, probe_param:3, probe_reset:1 |
| DR_FF | 89 | ip_seed1:30, ip_seed2026:28, ip_seed42:28, probe_param:3 |
| DR_55 | 85 | ip_seed1:28, ip_seed2026:27, ip_seed42:27, probe_param:3 |
| DR_AA | 84 | ip_seed1:27, ip_seed2026:27, ip_seed42:27, probe_param:3 |

Bin chua phu: khong co

FCOV_PASSED
