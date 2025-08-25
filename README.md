# Token Mixer

- Deposit: users can deposit eth, fixed amount (0.01 ETH)
- Withdraw: users can withdraw with a zk proof, generated offchain

## Proof

- Commitment is stored in a merkle tree
  - proposed root
  - merkle proof
- Check the nullifier matches the public nullifier hash
- Calculate commitment using secret and nullifier

### Private inputs

- Secret
- Nullifier
- Merkle proof
- is node even index?

### Public inputs

- Nullifier hash
- Proposed root hash
