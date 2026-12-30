import { network } from "hardhat";

const { ethers, networkName } = await network.create();

console.log(`Deploying contracts to network: ${networkName}`);

const [deployer] = await ethers.getSigners();
console.log("Deployer:", deployer.address);

const nft = await ethers.deployContract("MyNFT");
await nft.waitForDeployment();
const nftAddress = await nft.getAddress();
console.log("MyNFT deployed to:", nftAddress);

const marketplace = await ethers.deployContract("NFTMarketplace");
await marketplace.waitForDeployment();
const marketplaceAddress = await marketplace.getAddress();
console.log("NFTMarketplace deployed to:", marketplaceAddress);

const feeBps = await marketplace.feeBps();
console.log("Marketplace owner:", await marketplace.owner());
console.log("Marketplace fee (bps):", feeBps.toString());
