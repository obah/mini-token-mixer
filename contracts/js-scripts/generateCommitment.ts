import { Barretenberg, Fr } from "@aztec/bb.js";
import { ethers } from "ethers";

(async () => {
  try {
    const bb = await Barretenberg.new();

    const nullifier = Fr.random();
    const secret = Fr.random();

    const commitment: Fr = await bb.poseidon2Hash([nullifier, secret]);

    const result = ethers.AbiCoder.defaultAbiCoder().encode(
      ["bytes32", "bytes32", "bytes32"],
      [commitment.toBuffer(), nullifier.toBuffer(), secret.toBuffer()]
    );

    process.stdout.write(result);
    process.exit(0);
  } catch (error) {
    console.error("DEBUG: Script failed during execution.", error);
    process.exit(1);
  }
})();
