//SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

/**
 * @title Mixer (tutorial project on tornado cash)
 */

import {IncrementalMerkleTree, Poseidon2} from "./IncrementMerkleTree.sol";
import {IVerifier} from "./Verifier.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract Mixer is IncrementalMerkleTree, ReentrancyGuard {
    IVerifier public immutable i_verifier;

    uint256 public constant DENOMINATION = 0.01 ether;
    mapping(bytes32 => bool) public s_commitments;
    mapping(bytes32 => bool) public s_nullifierHashes;

    //events
    event Mixer__Deposit(
        bytes32 indexed commitment,
        uint32 leafIndex,
        uint256 timestamp
    );
    event Mixer__Withdraw(address indexed to, bytes32 nullifierHash);

    //errors
    error Mixer__CommitmentAlreadyAdded(bytes32 commitment);
    error Mixer__InvalidProof(bytes proof);
    error Mixer__InvalidAmount(uint256 amount, uint256 denomination);
    error Mixer__InvalidRootHash(bytes32 rootHash);
    error Mixer__NullifierUsed(bytes32 nullifierHash);
    error Mixer__TransferFailed(address to, uint256 amount);

    constructor(
        IVerifier _verifier,
        Poseidon2 _hasher,
        uint32 _merkleTreeDepth
    ) IncrementalMerkleTree(_merkleTreeDepth, _hasher) {
        i_verifier = _verifier;
    }

    /// @notice Deposit Ether into the mixer
    /// @param _commitment poseidon commitment of the nullifier and secret (generated off chain)
    function deposit(bytes32 _commitment) external payable nonReentrant {
        //check whether commitment has been used so we can avoid multiple deposits
        if (s_commitments[_commitment]) {
            revert Mixer__CommitmentAlreadyAdded(_commitment);
        }

        if (msg.value != DENOMINATION) {
            revert Mixer__InvalidAmount(msg.value, DENOMINATION);
        }

        //allow user send ETH (fixed amount)
        //add commitment to onchain IMT containing all commitments
        uint32 insertedLeafIndex = _insert(_commitment);
        s_commitments[_commitment] = true;

        emit Mixer__Deposit(_commitment, insertedLeafIndex, block.timestamp);
    }

    /// @notice Withdraw Ether in private manner
    /// @notice we cant take commitment as a param because the can link the deposit to withdrawal
    /// @param _proof a zk proof of the commitment meaning user has right to withdraw
    /// @param _rootHash the root hash of the IMT containing all commitments
    /// @param _nullifierHash the nullifier hash of the user's deposit to avoid double spending
    /// @param _receiver the address to receive the withdrawn funds
    /// @dev proof is generated off chain and verified using verifier smart contract
    function withdraw(
        bytes memory _proof,
        bytes32 _rootHash,
        bytes32 _nullifierHash,
        address _receiver
    ) external nonReentrant {
        //check rootHash in proof matches rootHash on chain
        // if (_rootHash != s_root) {
        if (!isKnownRoot(_rootHash)) {
            revert Mixer__InvalidRootHash(_rootHash);
        }

        //check _proof is valid by calling verifier contract
        bytes32[] memory publicInputs = new bytes32[](3);
        publicInputs[0] = _rootHash;
        publicInputs[1] = _nullifierHash;
        publicInputs[2] = bytes32(uint256(uint160(_receiver)));

        bool proofVerified = i_verifier.verify(_proof, publicInputs);
        if (!proofVerified) {
            revert Mixer__InvalidProof(_proof);
        }

        //check nullifier hasnt been used to avoid multiple withdrawals
        if (s_nullifierHashes[_nullifierHash]) {
            revert Mixer__NullifierUsed(_nullifierHash);
        }

        s_nullifierHashes[_nullifierHash] = true;

        //send the user the funds
        (bool success, ) = payable(_receiver).call{value: DENOMINATION}("");

        if (!success) {
            revert Mixer__TransferFailed(_receiver, DENOMINATION);
        }

        emit Mixer__Withdraw(_receiver, _nullifierHash);
    }

    function isKnownRoot(bytes32 _root) public view returns (bool) {
        if (_root == bytes32(0)) {
            return false;
        }

        //check is _root matches any root in s_roots
        uint32 _currentIndex = s_currentRootIndex;
        uint32 i = _currentIndex;

        do {
            if (_root == s_roots[i]) {
                return true;
            }

            if (i == 0) {
                i = ROOT_MAX_SIZE;
            }
            i--;
        } while (i != _currentIndex);

        return false;
    }
}
