//SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {Mixer} from "../src/Mixer.sol";
import {HonkVerifier} from "../src/Verifier.sol";
import {IncrementalMerkleTree, Poseidon2} from "../src/IncrementMerkleTree.sol";
import {Test, console} from "forge-std/Test.sol";

contract MixerTest is Test {
    Mixer public mixer;
    HonkVerifier public verifier;
    Poseidon2 public hasher;

    address public receipient = makeAddr("golden_beards");

    function setUp() public {
        verifier = new HonkVerifier();
        hasher = new Poseidon2();
        mixer = new Mixer(verifier, hasher, 20);
    }

    function _getCommitment()
        internal
        returns (bytes32 _commitment, bytes32 _nullifier, bytes32 _secret)
    {
        string[] memory inputs = new string[](3);
        inputs[0] = "npx";
        inputs[1] = "tsx";
        inputs[2] = "js-scripts/generateCommitment.ts";
        bytes memory result = vm.ffi(inputs);
        (_commitment, _nullifier, _secret) = abi.decode(
            result,
            (bytes32, bytes32, bytes32)
        );

        return (_commitment, _nullifier, _secret);
    }

    function _getProof(
        bytes32 _nullifier,
        bytes32 _secret,
        bytes32[] memory leaves
    ) internal returns (bytes memory proof, bytes32[] memory publicInputs) {
        string[] memory inputs = new string[](6 + leaves.length);

        inputs[0] = "npx";
        inputs[1] = "tsx";
        inputs[2] = "js-scripts/generateProof.ts";
        inputs[3] = vm.toString(_nullifier);
        inputs[4] = vm.toString(_secret);
        inputs[5] = vm.toString(bytes32(uint256(uint160(receipient))));

        for (uint256 i = 0; i < leaves.length; i++) {
            inputs[6 + i] = vm.toString(leaves[i]);
        }

        bytes memory result = vm.ffi(inputs);
        (proof, publicInputs) = abi.decode(result, (bytes, bytes32[]));

        (proof, publicInputs);
    }

    function testMakeDeposit() public {
        //create commitment;
        (
            bytes32 _commitment,
            bytes32 _nullifier,
            bytes32 _secret
        ) = _getCommitment();

        vm.expectEmit(true, false, false, true);
        emit Mixer.Mixer__Deposit(_commitment, 0, block.timestamp);
        //make a deposit
        mixer.deposit{value: mixer.DENOMINATION()}(_commitment);

        assertEq(address(mixer).balance, mixer.DENOMINATION());
    }

    function testWithdrawal() public {
        // make deposit
        (
            bytes32 _commitment,
            bytes32 _nullifier,
            bytes32 _secret
        ) = _getCommitment();
        mixer.deposit{value: mixer.DENOMINATION()}(_commitment);

        //leaves are all the commitments that have been added to the tree
        //gotten from the deposit event
        bytes32[] memory leaves = new bytes32[](1);
        leaves[0] = _commitment;

        // create a proof
        (bytes memory _proof, bytes32[] memory _publicInputs) = _getProof(
            _nullifier,
            _secret,
            leaves
        );

        assertTrue(verifier.verify(_proof, _publicInputs));

        // withdraw
        assertEq(receipient.balance, 0);
        mixer.withdraw(_proof, _publicInputs[0], _publicInputs[1], receipient);
        assertEq(receipient.balance, mixer.DENOMINATION());
        assertEq(address(mixer).balance, 0);
    }

    function testAnotherAddressToProofWithdrawal() public {
        (
            bytes32 _commitment,
            bytes32 _nullifier,
            bytes32 _secret
        ) = _getCommitment();
        mixer.deposit{value: mixer.DENOMINATION()}(_commitment);

        bytes32[] memory leaves = new bytes32[](1);
        leaves[0] = _commitment;

        (bytes memory _proof, bytes32[] memory _publicInputs) = _getProof(
            _nullifier,
            _secret,
            leaves
        );

        address attacker = makeAddr("black-beards");
        vm.prank(attacker);
        vm.expectRevert();
        mixer.withdraw(_proof, _publicInputs[0], _publicInputs[1], attacker);
    }
}
