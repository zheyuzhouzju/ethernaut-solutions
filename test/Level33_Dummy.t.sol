// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {DummyFactory} from "../src/levels/DummyFactory.sol";
import {Dummy} from "../src/levels/Dummy.sol";

// Level 33: Dummy —— 无任何访问控制，直接调用
contract Level33_Dummy_Test is Test {
    DummyFactory public factory;
    Dummy public instance;

    function setUp() public {
        factory = new DummyFactory();
        instance = Dummy(factory.createInstance(address(0)));
        assertFalse(instance.completed(), "should start incomplete");
    }

    function test_Solve() public {
        instance.setCompleted(true);
        assertTrue(instance.completed(), "not completed");
        assertTrue(
            factory.validateInstance(payable(address(instance)), address(0)),
            "level 33 not cleared"
        );
    }
}
