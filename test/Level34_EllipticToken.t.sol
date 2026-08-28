// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {EllipticTokenFactory} from "../src/levels/EllipticTokenFactory.sol";
import {EllipticToken} from "../src/levels/EllipticToken.sol";

// Level 34: EllipticToken —— ECDSA 缺哈希步骤 → 签名伪造
// permit 用 bytes32(amount) 直接当消息哈希做 recover（无哈希）→ 可构造"任意消息"的伪造签名
// ① 从公开的 aliceSignature 恢复 ALICE 公钥：Q = r⁻¹(sR − hG)
// ② 选随机 u1,u2：P1 = u1·G + u2·Q → r = P1.x, s = r·u2⁻¹, e(amount) = r·u1·u2⁻¹
//    （消息由攻击者决定——对"哈希"消息做不到，对"非哈希"数据可以）
// ③ permit 伪造签名 → approve(ALICE, player) → transferFrom 抽干
contract Level34_EllipticToken_Test is Test {
    EllipticTokenFactory public factory;
    EllipticToken public instance;

    address constant ALICE = 0xA11CE84AcB91Ac59B0A4E2945C9157eF3Ab17D4e;
    uint256 constant INITIAL_AMOUNT = 10 ether;

    address public player;
    uint256 public playerKey;

    function setUp() public {
        (player, playerKey) = makeAddrAndKey("Player");
        factory = new EllipticTokenFactory();
        instance = EllipticToken(factory.createInstance(player));
        assertEq(instance.balanceOf(ALICE), INITIAL_AMOUNT, "ALICE should start with 10 ETK");
    }

    function test_Solve() public {
        // ① 伪造的 ALICE 签名（官方脚本 EllipticToken.py 的输出：对"消息=amount"的伪造签名）
        bytes32 r = bytes32(uint256(0xd3433fe216c991674d4c7e2186460a412b91c976c44569433a0985dffc099b02));
        bytes32 s = bytes32(uint256(0x16417451991575e0cdfc4aaff865deb0843abf95f606aed775fda4e40e047e14));
        uint8 v = 27;
        uint256 amount = uint256(0x59e540931475e32e9ace9d434a5667767f569cd3c8316ea28398398bac06df55);
        bytes memory aliceSpoofed = abi.encodePacked(r, s, v);

        // ② spender（player）对 permitAcceptHash 的真实签名
        bytes32 permitAcceptHash = keccak256(abi.encodePacked(ALICE, player, amount));
        (v, r, s) = vm.sign(playerKey, permitAcceptHash);
        bytes memory playerAcceptance = abi.encodePacked(r, s, v);

        // ③ permit：tokenOwner 恢复出 ALICE → approve(ALICE, player, amount)
        instance.permit(amount, player, aliceSpoofed, playerAcceptance);

        // ④ 抽干 ALICE 的 10 ETK（spender 是 player，由其调用）
        vm.prank(player);
        instance.transferFrom(ALICE, player, INITIAL_AMOUNT);

        assertEq(instance.balanceOf(ALICE), 0, "ALICE not drained");
        assertTrue(
            factory.validateInstance(payable(address(instance)), player),
            "level 34 not cleared"
        );
    }
}
