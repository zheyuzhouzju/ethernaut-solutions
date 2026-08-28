// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {MagicNumFactory} from "../src/levels/MagicNumFactory.sol";
import {MagicNum} from "../src/levels/MagicNum.sol";

interface Solver {
    function whatIsTheMeaningOfLife() external view returns (bytes32);
}

// Level 18: MagicNum
// 要求：solver 返回 bytes32(0x2a) 且 runtime code ≤ 10 字节 → Solidity 编译不可能，手写字节码
// runtime: 602a60005260206000f3（PUSH1 2a, PUSH1 0, MSTORE, PUSH1 20, PUSH1 0, RETURN）
// creation: PUSH10 runtime → MSTORE → RETURN memory[22..32)
contract Level18_MagicNum_Test is Test {
    MagicNumFactory public factory;
    MagicNum public instance;

    function setUp() public {
        factory = new MagicNumFactory();
        instance = MagicNum(factory.createInstance(address(0)));
    }

    function test_Solve() public {
        // creation code: 69 602a60005260206000f3 6000 52 600a 6016 f3
        bytes memory creationCode = hex"69602a60005260206000f3600052600a6016f3";
        address solver;
        assembly {
            solver := create(0, add(creationCode, 0x20), mload(creationCode))
        }
        require(solver != address(0), "deploy failed");

        // runtime code 必须 ≤ 10 字节
        uint256 size;
        assembly {
            size := extcodesize(solver)
        }
        assertLe(size, 10, "runtime code exceeds 10 bytes");

        // 返回值必须是 bytes32 0x2a
        assertEq(
            Solver(solver).whatIsTheMeaningOfLife(),
            bytes32(uint256(42)),
            "solver does not return 42"
        );

        instance.setSolver(solver);
        assertTrue(
            factory.validateInstance(payable(address(instance)), address(0)),
            "level 18 not cleared"
        );
    }
}
