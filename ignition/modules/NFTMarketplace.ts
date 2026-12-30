import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("NFTMarketplaceModule", (m) => {
  const myNFT = m.contract("MyNFT");
  const marketplace = m.contract("NFTMarketplace");
  return { myNFT, marketplace };
});