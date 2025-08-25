use dep::poseidon::poseidon2::Poseidon2::hash;

mod merkle_tree;

fn main(
    //public inputs
    root_hash: pub Field,
    nullifier_hash: pub Field,
    recipient_address: pub Field,
    //private inputs
    nullifier: Field,
    secret: Field,
    merkle_proof: [Field; 20],
    is_even: [bool; 20],
) {
    // compute the commitment using Poseidon(nullifier, secret)
    let commitment: Field = hash([nullifier, secret], 2);

    // check nullifier matches nullifier hash
    let computed_nullifier_hash: Field = hash([nullifier], 1);

    assert(computed_nullifier_hash == nullifier_hash, "Invalid nullifier hash");

    //check the commitment is in the merkle tree
    let computed_merkle_root = merkle_tree::compute_merkle_root(commitment, merkle_proof, is_even);

    assert(computed_merkle_root == root_hash, "Invalid merkle proof");
}

// #[test]
// fn test_main() {
//     main(1, 2);
// }
