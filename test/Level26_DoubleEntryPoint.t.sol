// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "openzeppelin-contracts-08/token/ERC20/IERC20.sol";
import {
    DoubleEntryPoint,
    CryptoVault,
    LegacyToken,
    Forta,
    IForta,
    IDetectionBot
} from "../src/levels/DoubleEntryPoint.sol";
import {DoubleEntryPointFactory} from "../src/levels/DoubleEntryPointFactory.sol";

// 检测机器人：delegateTransfer(to, value, origSender) 中 origSender == cryptoVault
// 意味着 vault 在 sweep LGT —— 会被劫持成偷 underlying，必须 raiseAlert 拦截
contract DetectionBot is IDetectionBot {
    address public cryptoVault;

    constructor(address _cryptoVault) {
        cryptoVault = _cryptoVault;
    }

    function handleTransaction(address user, bytes calldata msgData) external override {
        (, , address origSender) = abi.decode(msgData[4:], (address, uint256, address));
        if (origSender == cryptoVault) {
            IForta(msg.sender).raiseAlert(user);
        }
    }
}

// Level 26: DoubleEntryPoint —— 防御题
// LGT.transfer 委托给 DET.delegateTransfer：sweepToken(LGT) 会偷走 underlying(DET)
// 防御：DetectionBot 检测 origSender == vault 的 delegateTransfer → raiseAlert → fortaNotify revert
contract Level26_DoubleEntryPoint_Test is Test {
    address public player = makeAddr("player");
    DoubleEntryPointFactory public factory;
    DoubleEntryPoint public det;
    LegacyToken public lgt;
    CryptoVault public vault;
    Forta public forta;

    function setUp() public {
        factory = new DoubleEntryPointFactory();
        det = DoubleEntryPoint(factory.createInstance(player));
        lgt = LegacyToken(det.delegatedFrom());
        vault = CryptoVault(det.cryptoVault());
        forta = det.forta();

        assertEq(det.balanceOf(address(vault)), 100 ether, "vault should hold 100 DET");
        assertEq(lgt.balanceOf(address(vault)), 100 ether, "vault should hold 100 LGT");
    }

    // 演示漏洞：没有检测机器人时，sweep LGT 会偷走 underlying
    // 注意：LGT 余额分毫不动（transfer 被委托到 DET），被偷的是 DET
    function test_attack_works_without_bot() public {
        vault.sweepToken(IERC20(address(lgt)));

        assertEq(lgt.balanceOf(address(vault)), 100 ether, "LGT untouched (transfer hijacked)");
        assertEq(det.balanceOf(address(vault)), 0, "underlying should be stolen (bug demo)");
    }

    function test_Solve() public {
        // player 部署并注册检测机器人
        DetectionBot bot = new DetectionBot(address(vault));
        vm.prank(player);
        forta.setDetectionBot(address(bot));
        assertEq(address(forta.usersDetectionBots(player)), address(bot), "bot not registered");

        // 攻击被拦截：sweep 必须 revert，underlying 分毫不动
        vm.expectRevert(bytes("Alert has been triggered, reverting"));
        vault.sweepToken(IERC20(address(lgt)));

        assertEq(det.balanceOf(address(vault)), 100 ether, "underlying moved");
        assertTrue(
            factory.validateInstance(payable(address(det)), player),
            "level 26 not cleared"
        );
    }
}
