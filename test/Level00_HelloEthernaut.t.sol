// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {InstanceFactory} from "../src/levels/InstanceFactory.sol";
import {Instance} from "../src/levels/Instance.sol";

// Level 0: Hello Ethernaut
// 本关教学点：顺着 ABI 线索探索合约，以及「链上没有秘密」——public 变量直接可读
contract Level00_HelloEthernaut_Test is Test {
    address public player = makeAddr("player");
    InstanceFactory public factory;
    Instance public instance;

    function setUp() public {
        factory = new InstanceFactory();
        instance = Instance(factory.createInstance(player));
    }

    function test_Solve() public {
        // ===== 线索链：一步步问出来 =====
        assertEq(instance.info(), "You will find what you need in info1().");
        assertEq(instance.info1(), 'Try info2(), but with "hello" as a parameter.');
        assertEq(
            instance.info2("hello"),
            "The property infoNum holds the number of the next info method to call."
        );
        assertEq(instance.infoNum(), 42);
        assertEq(instance.info42(), "theMethodName is the name of the next method.");
        assertEq(instance.theMethodName(), "The method name is method7123949.");
        assertEq(instance.method7123949(), "If you know the password, submit it to authenticate().");

        // ===== 关键一步：密码就在链上，直接读 =====
        // public 变量自带 getter；就算改成 private 也能从存储槽读出来——链上没有秘密
        string memory password = instance.password();

        // ===== 过关 =====
        instance.authenticate(password);
        assertTrue(factory.validateInstance(payable(address(instance)), player), "level 0 not cleared");
    }
}
