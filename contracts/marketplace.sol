// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract NFTMarketplace is ReentrancyGuard, Ownable {
    struct Listing {
        uint256 listingId;
        address nftAddress;
        uint256 tokenId;
        address seller;
        uint256 price; // in Wei
        bool active;
    }

    uint256 private _nextListingId = 1;
    uint256 public feeBps = 250; // 2.5% platform fee (250 / 10000)
    uint256 public accumulatedFees;

    mapping(uint256 => Listing) public listings;
    mapping(address => uint256) public proceeds;

    event ItemListed(
        uint256 indexed listingId,
        address indexed seller,
        address indexed nftAddress,
        uint256 tokenId,
        uint256 price
    );
    event ItemSold(
        uint256 indexed listingId,
        address indexed buyer,
        address indexed seller,
        address nftAddress,
        uint256 tokenId,
        uint256 price
    );
    event ListingCanceled(uint256 indexed listingId, address indexed seller);
    event PriceUpdated(uint256 indexed listingId, uint256 newPrice);
    event ProceedsWithdrawn(address indexed seller, uint256 amount);
    event FeesWithdrawn(address indexed owner, uint256 amount);

    constructor() Ownable(msg.sender) {}

    // 1. List an NFT for sale
    function listItem(
        address nftAddress,
        uint256 tokenId,
        uint256 price
    ) external returns (uint256) {
        require(price > 0, "Price must be > 0");

        IERC721 nft = IERC721(nftAddress);
        require(nft.ownerOf(tokenId) == msg.sender, "Not the NFT owner");
        require(
            nft.getApproved(tokenId) == address(this) ||
                nft.isApprovedForAll(msg.sender, address(this)),
            "Marketplace not approved"
        );

        uint256 listingId = _nextListingId++;
        listings[listingId] = Listing({
            listingId: listingId,
            nftAddress: nftAddress,
            tokenId: tokenId,
            seller: msg.sender,
            price: price,
            active: true
        });

        emit ItemListed(listingId, msg.sender, nftAddress, tokenId, price);
        return listingId;
    }

    // 2. Buy a listed NFT (send exact price in Wei)
    function buyItem(uint256 listingId) external payable nonReentrant {
        Listing storage item = listings[listingId];
        require(item.active, "Listing not active");
        require(msg.sender != item.seller, "Seller cannot buy own NFT");
        require(msg.value == item.price, "Incorrect ETH amount");

        item.active = false;

        uint256 fee = (item.price * feeBps) / 10000;
        uint256 sellerAmount = item.price - fee;

        accumulatedFees += fee;
        proceeds[item.seller] += sellerAmount;

        IERC721(item.nftAddress).safeTransferFrom(
            item.seller,
            msg.sender,
            item.tokenId
        );

        emit ItemSold(
            listingId,
            msg.sender,
            item.seller,
            item.nftAddress,
            item.tokenId,
            item.price
        );
    }

    // 3. Cancel an active listing
    function cancelListing(uint256 listingId) external {
        Listing storage item = listings[listingId];
        require(item.active, "Listing not active");
        require(item.seller == msg.sender, "Not the seller");

        item.active = false;
        emit ListingCanceled(listingId, msg.sender);
    }

    // 4. Update listing price
    function updatePrice(uint256 listingId, uint256 newPrice) external {
        require(newPrice > 0, "Price must be > 0");
        Listing storage item = listings[listingId];
        require(item.active, "Listing not active");
        require(item.seller == msg.sender, "Not the seller");

        item.price = newPrice;
        emit PriceUpdated(listingId, newPrice);
    }

    // 5. Seller withdraws earnings (pull payment pattern)
    function withdrawProceeds() external nonReentrant {
        uint256 amount = proceeds[msg.sender];
        require(amount > 0, "No proceeds to withdraw");

        proceeds[msg.sender] = 0;
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Transfer failed");

        emit ProceedsWithdrawn(msg.sender, amount);
    }

    // 6. Marketplace owner withdraws platform fees
    function withdrawFees() external onlyOwner nonReentrant {
        uint256 amount = accumulatedFees;
        require(amount > 0, "No fees to withdraw");

        accumulatedFees = 0;
        (bool success, ) = payable(owner()).call{value: amount}("");
        require(success, "Fee transfer failed");

        emit FeesWithdrawn(owner(), amount);
    }

    // 7. Marketplace owner updates fee (max 10%)
    function setFeeBps(uint256 newFeeBps) external onlyOwner {
        require(newFeeBps <= 1000, "Fee cannot exceed 10%");
        feeBps = newFeeBps;
    }

    // --- Read / View Functions ---

    function getListing(uint256 listingId)
        external
        view
        returns (Listing memory)
    {
        return listings[listingId];
    }

    function getTotalListings() external view returns (uint256) {
        return _nextListingId - 1;
    }

    function getActiveListings() external view returns (Listing[] memory) {
        uint256 total = _nextListingId - 1;
        uint256 activeCount = 0;

        for (uint256 i = 1; i <= total; i++) {
            if (listings[i].active) {
                activeCount++;
            }
        }

        Listing[] memory result = new Listing[](activeCount);
        uint256 idx = 0;
        for (uint256 i = 1; i <= total; i++) {
            if (listings[i].active) {
                result[idx++] = listings[i];
            }
        }
        return result;
    }
}