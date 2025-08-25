import { Barretenberg, Fr, UltraHonkBackend } from "@aztec/bb.js";
import { ethers } from "ethers";
import { Noir } from "@noir-lang/noir_js";
import path from "path";
import fs from "fs";
import { merkleTree } from "./merkleTree";

const circuitPath = path.resolve(
  __dirname,
  "../../circuits/target/circuits.json"
);

const circuit = JSON.parse(fs.readFileSync(circuitPath, "utf8"));

(async () => {
  const bb = await Barretenberg.new();

  const inputs = process.argv.slice(2);

  const nullifier = inputs[0];
  const secret = inputs[1];
  const receipient = inputs[2];
  const leaves = inputs.slice(3);

  const commitment = await bb.poseidon2Hash([
    Fr.fromString(nullifier),
    Fr.fromString(secret),
  ]);
  const nullifierHash = await bb.poseidon2Hash([Fr.fromString(nullifier)]);

  const tree = await merkleTree(leaves);
  const merkleProof = tree.proof(tree.getIndex(commitment.toString()));

  try {
    const noir = new Noir(circuit);
    const honk = new UltraHonkBackend(circuit.bytecode, { threads: 1 });

    const input = {
      //public inputs
      root_hash: merkleProof.root.toString(),
      nullifier_hash: nullifierHash.toString(),
      recipient_address: receipient,
      //private inputs
      nullifier: nullifier,
      secret: secret,
      merkle_proof: merkleProof.pathElements.map((element) =>
        element.toString()
      ),
      is_even: merkleProof.pathIndices.map((index) => index % 2 === 0),
    };

    const { witness } = await noir.execute(input);

    const { proof, publicInputs } = await honk.generateProof(witness, {
      keccak: true,
    });

    const result = ethers.AbiCoder.defaultAbiCoder().encode(
      ["bytes", "bytes32[]"],
      [proof, publicInputs]
    );

    process.stdout.write(result);
    process.exit(0);
  } catch (error) {
    console.error("DEBUG: Script failed during execution.", error);
    process.exit(1);
  }
})();
