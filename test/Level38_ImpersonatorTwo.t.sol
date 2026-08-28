// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {ImpersonatorTwoFactory} from "../src/levels/ImpersonatorTwoFactory.sol";
import {ImpersonatorTwo} from "../src/levels/ImpersonatorTwo.sol";

// Level 38: ImpersonatorTwo —— ECDSA nonce 重用 → 私钥泄露
// 两个公开签名 r 相同（同一随机数 k 签两条消息）：
//   k = (z1-z2)/(s1-s2)，sk = r⁻¹(s1·k - z1)
// 恢复 owner 私钥后签任意消息：setAdmin(player) + switchLock 解锁 + withdraw
// 签名用官方脚本 ImpersonatorTwo.py 生成（针对固定 player 地址 0xF16989b7...）
contract Level38_ImpersonatorTwo_Test is Test {
    // 固定 player 地址（与官方脚本签名的消息一致）
    address payable public player = payable(address(0xF16989b7A9970Ac3a117Ad45b5eCEa6CEF31f208));
    ImpersonatorTwoFactory public factory;
    ImpersonatorTwo public instance;

    function setUp() public {
        factory = new ImpersonatorTwoFactory();
        instance = ImpersonatorTwo(payable(factory.createInstance{value: 0.001 ether}(player)));
        assertEq(address(instance).balance, 0.001 ether);
    }

    function test_Solve() public {
        // 用泄露的 owner 私钥签的新签名（官方脚本输出）
        bytes memory setAdminSig = abi.encodePacked(
            hex"e5648161e95dbf2bfc687b72b745269fa906031e2108118050aba59524a23c40",
            hex"701d59ccb1c72824452441d95444aa250ef592082f0f81957de7c9a7b5c14553",
            uint8(28)
        );
        bytes memory switchLockSig = abi.encodePacked(
            hex"e5648161e95dbf2bfc687b72b745269fa906031e2108118050aba59524a23c40",
            hex"2a04aa67c7760a7bec982fde4b387e1e62dc26ba69dd74444e68ffe28851375e",
            uint8(28)
        );

        vm.startPrank(player);
        instance.setAdmin(setAdminSig, player);   // nonce 2→3，admin = player
        instance.switchLock(switchLockSig);       // nonce 3→4，locked = false
        instance.withdraw();                      // onlyAdmin ✓ + !locked ✓
        vm.stopPrank();

        assertEq(address(instance).balance, 0, "funds not drained");
        assertTrue(
            factory.validateInstance(payable(address(instance)), player),
            "level 38 not cleared"
        );
    }
}
