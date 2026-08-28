# Ethernaut Playbook — Vulnerability Patterns & Testing Pitfalls

A cross-level index distilled from all 42 solved levels. Use it as a pre-contest
checklist: scan the target with Part 1, avoid environment traps with Part 2,
run the 5-minute sweep in Part 3.

## Part 1: Vulnerability Patterns

### 1. Signatures / ECDSA

| Level | Pattern | Trigger |
|---|---|---|
| Forger | EIP-2098 compact signature (64B `r\|\|vs`) vs standard (65B `r\|\|s\|\|v`) — same logical signature, different bytes | Uniqueness tracked by raw bytes (`keccak(signature)`) while `ECDSA.recover` accepts both encodings |
| Impersonator | Raw `ecrecover` without s low-half check: `(r, s, v)` and `(r, n−s, 1−v)` recover the **same** address | Bypasses byte-level signature reuse guards |
| ImpersonatorTwo | Same `r` across two signatures ⇒ same nonce k ⇒ private key recovery: `k = (z1−z2)/(s1−s2)`, `sk = r⁻¹(s1·k − z1)` | Check if published signatures share `r` |
| EllipticToken | `recover(rawData)` with no hash step — for any public key Q pick `u1,u2`, compute `P = u1·G + u2·Q`, then `r = P.x`, `s = r·u2⁻¹`, and the **message** is `e = r·u1·u2⁻¹` (attacker-chosen!) | Signature verification over non-hashed data |

Checklist: 64/65-byte encodings · s low-half enforcement · repeated r · missing hash · recover over raw data.

### 2. Reentrancy / CEI Violations

| Level | Pattern |
|---|---|
| GoodSamaritan | **State writes inside `try/catch` are rolled back** when the inner call reverts — an attacker contract cannot count its own callbacks; it must read external state (e.g. remaining balance) instead |
| UniqueNFT | Check-before-mint window + EIP-7702 delegated EOA (has code!) → reenter the non-`nonReentrant` EOA-only mint path; `tx.origin == msg.sender` still holds |
| NotOptimisticPortal | External calls **before** verification (CEI violation) → takeover owner/sequencer within the same transaction, then submit your own state root |
| BetHouse | `burn(msg.sender, balanceOf(msg.sender))` burns only the **current** balance — tokens transferred out before withdraw escape the burn → infinite mint loop with returned deposits |

### 3. Proxies / Storage Layout

| Level | Pattern |
|---|---|
| PuzzleWallet | Proxy slot collision: `pendingAdmin`(slot0)=logic `owner`, `admin`(slot1)=logic `maxBalance` → writing logic storage overwrites proxy admin |
| Motorbike | UUPS `initialize()` via proxy `delegatecall` writes **proxy** storage — implementation's own storage stays uninitialized → anyone can call `initialize()` directly on the implementation |
| AlienCodex | Solidity 0.5: `array.length--` underflows to 2²⁵⁶−1 (no checked arithmetic) and array access has **no bounds check** → arbitrary storage write; index = `2²⁵⁶ − keccak(1)` lands on slot 0 |

### 4. Calldata / ABI / Bit Packing

| Level | Pattern |
|---|---|
| Switch | ABI decoding chain: position = `4 + offset`; length at position; data after length. Forged calldata must follow this chain — a check reading fixed offset `calldatacopy(68,4)` can be decoupled from the offset-driven data |
| MagicAnimalCarousel | 96-bit encoding `<< 160` overflows low 16 bits into the NEXT_ID bitfield; `(id+1) % 65535` wraps 65536→1; `^` XOR write toggles instead of overwrites |
| HigherOrder | `uint8` parameter but `assembly { sstore(slot, calldataload(4)) }` writes the full 32-byte word (0.6 ABI has no high-bit check) |

### 5. Token / AMM Economics

| Level | Pattern |
|---|---|
| Dex | Price = pool balances, no slippage protection → iterative full-balance swaps drain the pool via integer-division floor |
| DexTwo | No token whitelist → inject fake ERC20; swap amount == dex's fake-token balance drains the entire real pool in one shot |
| Stake | `transferFrom` return value ignored → fake accounting; failed withdrawal `call` doesn't roll back state updates |

### 6. EIP-7702 (Prague)

| Level | Pattern |
|---|---|
| Cashback | Delegated EOA code = `0xEF0100 || delegate` (23B) — modifiers checking `msg.sender.code[3:23]` can be spoofed by a contract whose bytecode starts with `3B jump || targetAddr || JUMPDEST`; nonce lives in the EOA's own storage slot (set it with a same-layout helper delegate); transient storage (`tstore`) windows gate calls |
| UniqueNFT | Delegated EOA has code → `checkOnERC721Received` callback fires → reentrancy window on EOA-only functions |

### 7. DoS / Misc

| Level | Pattern |
|---|---|
| Denial | `call` with no gas limit + infinite loop burns 63/64 of gas; the outer frame keeps 1/64 — attack succeeds only when that remainder is below the remaining work (cold SSTORE ≈ 22K). Gas-limit dependent! |
| Recovery | CREATE address = `keccak(rlp([deployer, nonce]))[12:]` — brute-force nonce by checking `code.length > 0` |
| MagicNum | Hand-written runtime bytecode under 10 bytes: `602a60005260206000f3` |
| DoubleEntryPoint (defense) | Legacy token `transfer()` delegates to the new contract → `sweepToken(legacy)` actually steals the underlying. Detect by decoding `origSender` from calldata and raising an alert |

## Part 2: Foundry Testing Pitfalls

1. **payable-fallback contracts**: casting `address → Contract` requires `Contract(payable(addr))`.
2. **`tx.origin` in tests**: Foundry's tx.origin is the fixed runner address (`0x1804c8AB…`), NOT the test contract. For origin-sensitive logic use `vm.prank(addr, addr)` (sender, origin) or assert against `tx.origin`.
3. **`vm.expectRevert` return values are meaningless** — assert state unchanged instead.
4. **`msg.value` comes from the test contract** unless pranked; use `vm.deal` + prank for value-bearing calls.
5. **Legacy solc (0.5/0.6) levels**: separate `FOUNDRY_PROFILE` with its own `src` dir + pinned solc (auto-detect handles 0.6; 0.5 needs a profile with `solc = '0.5.17'`). Deploy via `vm.getCode("File.sol:Contract")` + assembly `create` — never import old-pragma sources into 0.8 tests.
6. **Foundry 1.7 enforces EIP-6780** (selfdestruct never deletes pre-existing contract code), even with `evm_version = "shanghai"` or `"paris"`. Simulate legacy deletion with `vm.etch(addr, "")`.
7. **JUMPDEST analysis vs disguised bytecode**: if a contract's code embeds a 20-byte address that contains PUSH opcodes (`0x60–0x7F`, e.g. `0x78 = PUSH25`), the analysis skips subsequent bytes and the intended JUMPDEST is never marked → `InvalidJump`. Fix: deploy the target in a loop until its address contains no `0x60–0x7F` bytes (~7% probability per try).
8. **bytes32 literals** below 2²⁵⁵ are typed as `int` and refuse conversion — use `abi.decode(hex"…", (bytes32))`.
9. **MPT inclusion proofs** (Optimism libs): proof list elements must be DATA_ITEMs — wrap each node with `writeBytes(nodeRlp)`; leaf path for secure tries = `0x20 || key`; single-leaf root = `keccak(RLP([path, value]))`; the first proof node must satisfy `keccak(encoded) == root`.
10. **string literals must be valid UTF-8** — embedding `0xff` bytes requires low-level call calldata (`abi.encodePacked(offset, len, data)`).
11. **Quote glob patterns**: `forge test --match-path 'test/Level*'` (Git Bash expands unquoted globs).
12. **Hand-rolled creation bytecode**: CODECOPY offset must count the creation-prefix bytes exactly (miscount = deployed code shifted by one byte).

## Part 3: 5-Minute Pre-Contest Sweep

1. **Signatures**: any ECDSA? → 64-byte variant replay · s-flip malleability · shared r (nonce reuse) · missing hash · recover over raw data.
2. **Proxies**: storage slot collision · uninitialized implementation · UUPS init guard.
3. **Transfers**: ignored transferFrom return · burn-only-current-balance · fake-token injection · fee-on-transfer assumptions.
4. **Reentrancy**: external call before state finalization · nonReentrant missing on one path · EOA-only path reachable via delegated EOA.
5. **Access control**: misspelled constructor · `address(this)` counted as owner · selector collisions with permissioned functions.
6. **DoS**: `call` without gas limit in a loop · unbounded arrays · gas-limit-dependent logic.
7. **Bitfields**: packed layouts · XOR writes · modulo wrap-around (`% MAX` off-by-one).
8. **Accounting**: pool balance as price oracle · last-element-skipped hash loops (`i < len - 1`).
