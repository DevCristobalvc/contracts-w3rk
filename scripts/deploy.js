const { ethers } = require("hardhat");
const fs = require("fs");
const path = require("path");

/**
 * W3RK Platform Deployment Script
 * Deploys all contracts in the correct order with proper initialization
 */
async function main() {
    console.log("🚀 Starting W3RK Platform Deployment...\n");

    const [deployer] = await ethers.getSigners();
    console.log("Deploying contracts with account:", deployer.address);
    console.log("Account balance:", ethers.formatEther(await deployer.provider.getBalance(deployer.address)), "ETH\n");

    const deployedContracts = {};
    const network = await ethers.provider.getNetwork();

    console.log(`Deploying to network: ${network.name} (Chain ID: ${network.chainId})\n`);

    // 1. Deploy ProfileRegistry first (base contract)
    console.log("📋 1. Deploying ProfileRegistry...");
    const ProfileRegistry = await ethers.getContractFactory("ProfileRegistry");
    const profileRegistry = await ProfileRegistry.deploy();
    await profileRegistry.waitForDeployment();
    const profileRegistryAddress = await profileRegistry.getAddress();
    deployedContracts.ProfileRegistry = profileRegistryAddress;
    console.log("✅ ProfileRegistry deployed to:", profileRegistryAddress);

    // 2. Deploy CVRegistry (depends on ProfileRegistry)
    console.log("\n📄 2. Deploying CVRegistry...");
    const CVRegistry = await ethers.getContractFactory("CVRegistry");
    const cvRegistry = await CVRegistry.deploy(profileRegistryAddress);
    await cvRegistry.waitForDeployment();
    const cvRegistryAddress = await cvRegistry.getAddress();
    deployedContracts.CVRegistry = cvRegistryAddress;
    console.log("✅ CVRegistry deployed to:", cvRegistryAddress);

    // 3. Deploy SkillsValidation (depends on ProfileRegistry)
    console.log("\n🎯 3. Deploying SkillsValidation...");
    const SkillsValidation = await ethers.getContractFactory("SkillsValidation");
    const skillsValidation = await SkillsValidation.deploy(profileRegistryAddress);
    await skillsValidation.waitForDeployment();
    const skillsValidationAddress = await skillsValidation.getAddress();
    deployedContracts.SkillsValidation = skillsValidationAddress;
    console.log("✅ SkillsValidation deployed to:", skillsValidationAddress);

    // 4. Deploy NetworkConnections (depends on ProfileRegistry)
    console.log("\n🤝 4. Deploying NetworkConnections...");
    const NetworkConnections = await ethers.getContractFactory("NetworkConnections");
    const networkConnections = await NetworkConnections.deploy(profileRegistryAddress);
    await networkConnections.waitForDeployment();
    const networkConnectionsAddress = await networkConnections.getAddress();
    deployedContracts.NetworkConnections = networkConnectionsAddress;
    console.log("✅ NetworkConnections deployed to:", networkConnectionsAddress);

    // 5. Deploy AchievementNFTs (depends on all other contracts)
    console.log("\n🏆 5. Deploying AchievementNFTs...");
    const AchievementNFTs = await ethers.getContractFactory("AchievementNFTs");
    const achievementNFTs = await AchievementNFTs.deploy(
        profileRegistryAddress,
        cvRegistryAddress,
        skillsValidationAddress,
        networkConnectionsAddress
    );
    await achievementNFTs.waitForDeployment();
    const achievementNFTsAddress = await achievementNFTs.getAddress();
    deployedContracts.AchievementNFTs = achievementNFTsAddress;
    console.log("✅ AchievementNFTs deployed to:", achievementNFTsAddress);

    console.log("\n🔧 6. Configuring contract permissions...");

    // Add CVRegistry as authorized verifier in ProfileRegistry
    try {
        await profileRegistry.addAuthorizedVerifier(cvRegistryAddress);
        console.log("✅ CVRegistry added as ProfileRegistry verifier");
    } catch (error) {
        console.log("⚠️  CVRegistry verifier setup failed:", error.message);
    }

    // Add SkillsValidation as authorized verifier in ProfileRegistry
    try {
        await profileRegistry.addAuthorizedVerifier(skillsValidationAddress);
        console.log("✅ SkillsValidation added as ProfileRegistry verifier");
    } catch (error) {
        console.log("⚠️  SkillsValidation verifier setup failed:", error.message);
    }

    // Add AchievementNFTs as authorized verifier in CVRegistry
    try {
        await cvRegistry.addAuthorizedVerifier(achievementNFTsAddress);
        console.log("✅ AchievementNFTs added as CVRegistry verifier");
    } catch (error) {
        console.log("⚠️  AchievementNFTs verifier setup failed:", error.message);
    }

    // Setup initial skills in SkillsValidation
    console.log("\n🎯 7. Setting up initial skills...");
    const initialSkills = [
        "JavaScript", "TypeScript", "React", "Node.js", "Python",
        "Solidity", "Web3", "Blockchain", "Smart Contracts", "DeFi",
        "UI/UX Design", "Product Management", "DevOps", "AWS", "Docker"
    ];

    for (const skill of initialSkills) {
        try {
            await skillsValidation.addSkillToSystem(skill);
            console.log(`✅ Added skill: ${skill}`);
        } catch (error) {
            console.log(`⚠️  Skill ${skill} setup failed:`, error.message);
        }
    }

    console.log("\n📊 8. Deployment Summary:");
    console.log("==========================================");
    for (const [contractName, address] of Object.entries(deployedContracts)) {
        console.log(`${contractName.padEnd(20)} : ${address}`);
    }
    console.log("==========================================");

    // Save deployment addresses to file
    const deploymentData = {
        network: {
            name: network.name,
            chainId: network.chainId.toString()
        },
        deployer: deployer.address,
        timestamp: new Date().toISOString(),
        contracts: deployedContracts,
        gasUsed: {
            // This would need to be calculated from transaction receipts
            note: "Gas usage tracking can be added for production deployments"
        }
    };

    const deploymentDir = path.join(__dirname, "../deployments");
    if (!fs.existsSync(deploymentDir)) {
        fs.mkdirSync(deploymentDir, { recursive: true });
    }

    const deploymentFile = path.join(deploymentDir, `deployment-${network.chainId}-${Date.now()}.json`);
    fs.writeFileSync(deploymentFile, JSON.stringify(deploymentData, null, 2));
    console.log(`\n💾 Deployment data saved to: ${deploymentFile}`);

    // Generate frontend constants file
    const frontendConstants = `// W3RK Platform Contract Addresses
// Generated on ${new Date().toISOString()}
// Network: ${network.name} (Chain ID: ${network.chainId})

export const W3RK_CONTRACTS = {
  PROFILE_REGISTRY: "${deployedContracts.ProfileRegistry}",
  CV_REGISTRY: "${deployedContracts.CVRegistry}",
  SKILLS_VALIDATION: "${deployedContracts.SkillsValidation}",
  NETWORK_CONNECTIONS: "${deployedContracts.NetworkConnections}",
  ACHIEVEMENT_NFTS: "${deployedContracts.AchievementNFTs}"
};

export const NETWORK_INFO = {
  chainId: ${network.chainId},
  name: "${network.name}"
};

export const DEPLOYER_ADDRESS = "${deployer.address}";
`;

    const constantsFile = path.join(deploymentDir, `constants-${network.chainId}.js`);
    fs.writeFileSync(constantsFile, frontendConstants);
    console.log(`📁 Frontend constants saved to: ${constantsFile}`);

    console.log("\n🎉 W3RK Platform deployment completed successfully!");
    console.log("\n🔗 Next steps:");
    console.log("1. Update your frontend with the new contract addresses");
    console.log("2. Verify contracts on block explorer if needed");
    console.log("3. Set up monitoring and alerts for the contracts");
    console.log("4. Configure additional validators and verifiers");
    console.log("5. Test the complete user flow end-to-end");

    return deployedContracts;
}

// Execute deployment
main()
    .then((contracts) => {
        console.log("\n✨ Deployment successful!");
        process.exit(0);
    })
    .catch((error) => {
        console.error("\n❌ Deployment failed:");
        console.error(error);
        process.exit(1);
    });