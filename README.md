# ethernaut-solutions

Local Foundry solutions to [OpenZeppelin Ethernaut](https://ethernaut.openzeppelin.com/) CTF levels 0-10,
written as exploit PoC tests. Each level is solved against its factory contract deployed locally —
no testnet, no faucet, fully reproducible.

## Run

```bash
forge test                    # all levels
forge test --match-path test/Level10_Reentrance.t.sol   # single level
forge test --match-path test/Level09_King.t.sol -vvvv   # full attack trace
```

Environment: Foundry 1.7.1, solc 0.8.35 (0.8 levels) + 0.6.12 (0.6 levels).

## Levels Solved

| Level | Contract | Vulnerability | Technique |
|---|---|---|---|
| 0 | Hello Ethernaut | tutorial | ABI exploration, reading public state |
| 1 | Fallback | ownership takeover | `receive()` hijacks owner after trivial `contribute` |
| 2 | Fallout | missing constructor | misspelled "constructor" (`Fal1out`) is a public function |
| 3 | Coin Flip | weak randomness | compute `blockhash / 2^255` in the same block |
| 4 | Telephone | `tx.origin` auth | middleman contract separates `tx.origin` from `msg.sender` |
| 5 | Token | integer underflow (0.6) | `20 - 21 = 2^256 - 1` |
| 6 | Delegation | `delegatecall` | send `pwn()` calldata into fallback; storage layout slot 0 collision |
| 7 | Force | forced ETH | `selfdestruct` bypasses empty contract |
| 8 | Vault | private storage | `vm.load` reads slot 1 (`eth_getStorageAt` equivalent) |
| 9 | King | DoS via rejecting ETH | contract without `receive` blocks refund → reclaim reverts |
| 10 | Re-entrancy | reentrancy | `withdraw` transfers before deducting; `receive` loops until drained |

## Test Techniques Used

- `vm.prank(sender, origin)` — simulate both `msg.sender` and `tx.origin`
- `vm.load(addr, slot)` — read raw storage (private variables are public on-chain)
- `vm.getCode("path:Contract")` + assembly `create` — deploy 0.6 contracts from a 0.8 test file, bypassing pragma conflicts
- `vm.roll` — advance blocks (one attack per block)
- `vm.expectRevert` — assert reverts via state unchanged (return values of reverted low-level calls are meaningless)

## Notes

- Level contracts (`src/levels/`) are © OpenZeppelin, MIT License, used for learning.
- Solutions and tests (`test/`) are my own work.
- 0.6-level factories use the bytecode-deploy pattern to avoid importing 0.6 sources into 0.8 test files.

## Author

[zheyuzhouzju](https://github.com/zheyuzhouzju)
