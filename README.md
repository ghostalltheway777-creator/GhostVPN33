# GhostVPN33 🔐

Dit eget WireGuard-VPN på en gratis Oracle Cloud-server. Din egen IP, ingen logning, fuld kontrol. Virker på PC + Android.

---

## Trin 1 — Opret den gratis Oracle-server
I Oracle Cloud-konsollen:
1. **Compute → Instances → Create instance**
2. **Image:** Canonical **Ubuntu 22.04** (eller 24.04)
3. **Shape:** `VM.Standard.E2.1.Micro` (Always Free) — eller A1.Flex (ARM, også gratis)
4. **Add SSH key:** generér/upload din nøgle (gem den private nøgle på PC'en)
5. Sørg for **Assign public IPv4 address** → **Create**
6. Noter serverens **offentlige IP**

## Trin 2 — Åbn VPN-porten (vigtigt!)
**Networking → Virtual Cloud Networks → [din VCN] → [subnet] → Security List → Add Ingress Rule:**
- Source CIDR: `0.0.0.0/0`
- IP Protocol: **UDP**
- Destination Port: **51820**
- → Add

## Trin 3 — Installér VPN'en (én kommando)
SSH ind på serveren:
```
ssh ubuntu@DIN-SERVER-IP -i din-noegle
```
Kør så:
```
curl -fsSL https://raw.githubusercontent.com/ghostalltheway777-creator/GhostVPN33/main/setup-wireguard.sh | sudo bash
```
Scriptet installerer alt og viser til sidst:
- En **QR-kode** → scan den i **WireGuard-appen** på din Android (Tilføj tunnel → scan QR)
- En **PC-profil** → kopier teksten til en `.conf`-fil og importér i **WireGuard til Windows**

## Trin 4 — Apps
- **PC:** WireGuard til Windows → https://www.wireguard.com/install/
- **Android:** "WireGuard" i Play Store

Tænd tunnelen → al din trafik går nu krypteret gennem din egen server. 🛡️

---
Søsterværktøjer: SpyGuard33 (PC + mobil anti-spionage).
