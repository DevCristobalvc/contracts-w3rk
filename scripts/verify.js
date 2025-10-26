const { ethers } = require("hardhat");

/**
 * Verify deployment script
 * Checks if all contracts are properly deployed and configured
 */
async function main() {
    console.log("🔍 Verifying W3RK Platform Deployment...\n");

    const [deployer] = await ethers.getSigners();
    console.log("Verification account:", deployer.address);

    // Contract addresses (replace with actual deployed addresses)
    const addresses = {
        profileRegistry: process.env.PROFILE_REGISTRY_ADDRESS,
        cvRegistry: process.env.CV_REGISTRY_ADDRESS,
        skillsValidation: process.env.SKILLS_VALIDATION_ADDRESS,
        networkConnections: process.env.NETWORK_CONNECTIONS_ADDRESS,
        achievementNFTs: process.env.ACHIEVEMENT_NFTS_ADDRESS
    };

    // Verify addresses are provided
    for (const [name, address] of Object.entries(addresses)) {
        if (!address) {
            console.log(`❌ Missing address for ${name}`);
            return;
        }
    }

    // Get contract instances
    const profileRegistry = await ethers.getContractAt("ProfileRegistry", addresses.profileRegistry);
    const cvRegistry = await ethers.getContractAt("CVRegistry", addresses.cvRegistry);
    const skillsValidation = await ethers.getContractAt("SkillsValidation", addresses.skillsValidation);
    const networkConnections = await ethers.getContractAt("NetworkConnections", addresses.networkConnections);
    const achievementNFTs = await ethers.getContractAt("AchievementNFTs", addresses.achievementNFTs);

    console.log("📋 Contract Verification Results:");
    console.log("=====================================");

    // Test ProfileRegistry
    try {
        const totalProfiles = await profileRegistry.getTotalProfiles();
        const isOwner = await profileRegistry.owner();
        console.log(`✅ ProfileRegistry: ${totalProfiles} profiles, Owner: ${isOwner === deployer.address ? 'Correct' : 'Incorrect'}`);
    } catch (error) {
        console.log("❌ ProfileRegistry verification failed:", error.message);
    }

    // Test CVRegistry
    try {
        const profileRegAddr = await cvRegistry.getProfileRegistryAddress();
        const isCorrectRef = profileRegAddr.toLowerCase() === addresses.profileRegistry.toLowerCase();
        console.log(`✅ CVRegistry: ProfileRegistry reference ${isCorrectRef ? 'Correct' : 'Incorrect'}`);
    } catch (error) {
        console.log("❌ CVRegistry verification failed:", error.message);
    }

    // Test SkillsValidation
    try {
        const availableSkills = await skillsValidation.getAvailableSkills();
        console.log(`✅ SkillsValidation: ${availableSkills.length} skills available`);
    } catch (error) {
        console.log("❌ SkillsValidation verification failed:", error.message);
    }

    // Test NetworkConnections
    try {
        const profileRegAddr = await networkConnections.getProfileRegistryAddress();
        const isCorrectRef = profileRegAddr.toLowerCase() === addresses.profileRegistry.toLowerCase();
        console.log(`✅ NetworkConnections: ProfileRegistry reference ${isCorrectRef ? 'Correct' : 'Incorrect'}`);
    } catch (error) {
        console.log("❌ NetworkConnections verification failed:", error.message);
    }

    // Test AchievementNFTs
    try {
        const name = await achievementNFTs.name();
        const symbol = await achievementNFTs.symbol();
        console.log(`✅ AchievementNFTs: "${name}" (${symbol})`);
    } catch (error) {
        console.log("❌ AchievementNFTs verification failed:", error.message);
    }

    console.log("\n🔗 Cross-Contract Integration Tests:");
    console.log("=====================================");

    // Test if contracts are properly linked
    try {
        // Create a test profile
        await profileRegistry.createProfile(
            "Test User",
            "test@w3rk.com",
            "QmTestHashForVerification123456789012345678"
        );
        
        console.log("✅ Profile creation test passed");
        
        // Test achievement minting
        await achievementNFTs.checkAndMintAchievements(deployer.address);
        console.log("✅ Achievement minting test passed");
        
    } catch (error) {
        console.log("⚠️  Integration test note:", error.message);
    }

    console.log("\n✨ Verification completed!");
}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error(error);
        process.exit(1);
    });