# MintRadar — Binance Agent ID Hackathon

Proyek untuk Binance Agent ID Hackathon (submit s/d 9 Des 2026 08:00 UTC).
Dua kontrak BSC (Solidity ^0.8.20, OpenZeppelin v5.0.2), dibangun + dites
dengan Foundry 1.9.0. **SUDAH DEPLOYED di BSC 2026-11-19 ~00:10 WIB**
(detail di bawah + `deployed.json`).

## Kontrak

### 1. MintRadarRegistry (`src/MintRadarRegistry.sol`)
Registry on-chain berisi mint gratis yang sudah divetting.
- Hanya pemegang Agent ID (SPACE ID, `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`,
  `balanceOf > 0`) yang bisa `submitMint` dan `attestMint`.
- Owner (kurator) memverifikasi (`verifyMint`) atau menolak (`rejectMint`)
  entry yang masih Pending.
- `constructor(address initialOwner)` — owner = dompet utama user
  `0xfe88A92Fa7906cc0b11a4AEF1afe6BAc6C23e282`, BUKAN deployer.
  Deploy direncanakan dari dompet farming `0xcfCf980807aDd008D34e811F25640036826E2A6C`.
- Tidak ada fungsi payable, tidak ada transfer token, tidak ada dana.

### 2. MintRadarPass (`src/MintRadarPass.sol`)
ERC-721 "MintRadar Pass" (MRP), gratis (gas saja), 1 per address,
hanya untuk pemegang Agent ID. Soulbound: semua transfer revert
(override `_update` — hanya minting dari `address(0)` yang diizinkan).
- `constructor(address initialOwner)` — owner = dompet utama (sama).
- Tidak ada admin minting; hanya holder sendiri yang bisa mint pass-nya.

## Tes

```
forge test   # 34 tes, semua lolos (21 Registry + 13 Pass)
```

Mock Agent ID minimal di `test/MintRadarRegistry.t.sol`; kode mock di-`etch`
ke alamat Agent ID asli supaya kontrak produksi (yang hardcode alamat itu)
bisa dites tanpa memanggil kontrak asli.

## Gas deploy (diukur nyata di anvil, Foundry 1.9.0)

| Kontrak | Gas deploy |
|---|---|
| MintRadarRegistry | 1.527.366 |
| MintRadarPass | 2.187.451 |
| Total | 3.714.817 |

Estimasi biaya di BSC (gas ~0,05–0,26 gwei, dicek 18 Nov 2026):
- @0,1 gwei: Registry ~0,000153 BNB, Pass ~0,000219 BNB, total ~0,00037 BNB
- @0,26 gwei: total ~0,00097 BNB
- @1 gwei: total ~0,0037 BNB (di atas saldo dompet utama 0,0017 BNB — deploy
  hanya saat gas BSC murah, atau danai dompet farming lebih dulu)

## ABI

`abi/MintRadarRegistry.json`, `abi/MintRadarPass.json` (dari `forge build`).

## Deploy (SUDAH — 2026-11-19 ~00:10 WIB, BSC chain 56)

Deployer: dompet farming `0xcfCf980807aDd008D34e811F25640036826E2A6C`
(didanai 0,0006 BNB dari dompet utama). Owner kedua kontrak: dompet utama
`0xfe88A92Fa7906cc0b11a4AEF1afe6BAc6C23e282` (via constructor `initialOwner`).

| Kontrak | Alamat | Tx | Blok | Gas |
|---|---|---|---|---|
| MintRadarRegistry | `0xc84A9Fd9A830C404337b7a328a11510b71F53Aa6` | `0x9b017b319e3ce0f8ef89708df88ad4846cdadde29128adeb44afcbc1c1957f5e` | 134348792 | 1.527.366 |
| MintRadarPass | `0x6022b03b8458CDec8537165CC481B78dBFa4c174` | `0x2e571513bf1a9fac9c4e81313ec1fd989939d2d2e565c049131c050639e59df8` | 134348805 | 2.187.451 |

Total biaya deploy: 0,0002229 BNB @ 0,06 gwei. Verifikasi source:
**Sourcify exact_match (creation + runtime) untuk kedua kontrak**
(2026-11-19 ~00:58 WIB); Sourcify meneruskan verifikasi Pass ke BscScan
otomatis. Catatan: deploy via ethers.js + browser User-Agent — `forge create`
gagal karena bsc-dataseed menolak client forge (403) dan `baw` tidak bisa
deploy kontrak (butuh `--to`).

## Catatan / penyimpangan dari spek

- Alamat Agent ID di spek ditulis lowercase (`0x60b9...022f`) — checksum
  EIP-55-nya tidak valid; solc menolak compile. Dipakai bentuk checksum
  yang benar: `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F` (alamat yang sama).
- `submitMint` mengembalikan `uint256 id` (tambahan kecil, berguna untuk
  frontend; tidak mengubah perilaku lain).
- Pass: event tambahan `PassMinted(address indexed to, uint256 indexed tokenId)`
  di samping event `Transfer` standar ERC-721.
- Pass: tanpa `tokenURI` custom (default OpenZeppelin; metadata bisa
  ditambah nanti tanpa mengubah kontrak).
- `forge build` memunculkan 1 lint warning (`reentrancy-events` di Pass:
  event di-emit setelah `_safeMint`). Benign: state `_tokenIdOf` sudah
  di-set SEBELUM `_safeMint`, jadi reentrancy via `onERC721Received`
  tetap diblokir oleh cek `AlreadyMinted`.
- Alamat Agent ID di-hardcode sebagai konstanta di kedua kontrak (bukan
  parameter constructor) supaya deploy tetap 1 argumen (`initialOwner`)
  dan gas lebih murah; tes memakai mock via `vm.etch`.
