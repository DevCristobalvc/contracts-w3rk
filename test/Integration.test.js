const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("W3RK Platform Integration Tests", function () {
    let profileRegistry, cvRegistry, skillsValidation, networkConnections, achievementNFTs;
    let owner, user1, user2, validator;
    let contracts = {};

    before(async function () {
        [owner, user1, user2, validator] = await ethers.getSigners();

        // Deploy contracts in correct order
        const ProfileRegistry = await ethers.getContractFactory("ProfileRegistry");
        profileRegistry = await ProfileRegistry.deploy();
        await profileRegistry.waitForDeployment();
        contracts.profileRegistry = await profileRegistry.getAddress();

        const CVRegistry = await ethers.getContractFactory("CVRegistry");
        cvRegistry = await CVRegistry.deploy(contracts.profileRegistry);
        await cvRegistry.waitForDeployment();
        contracts.cvRegistry = await cvRegistry.getAddress();

        const SkillsValidation = await ethers.getContractFactory("SkillsValidation");
        skillsValidation = await SkillsValidation.deploy(contracts.profileRegistry);
        await skillsValidation.waitForDeployment();
        contracts.skillsValidation = await skillsValidation.getAddress();

        const NetworkConnections = await ethers.getContractFactory("NetworkConnections");
        networkConnections = await NetworkConnections.deploy(contracts.profileRegistry);
        await networkConnections.waitForDeployment();
        contracts.networkConnections = await networkConnections.getAddress();

        const AchievementNFTs = await ethers.getContractFactory("AchievementNFTs");
        achievementNFTs = await AchievementNFTs.deploy(
            contracts.profileRegistry,
            contracts.cvRegistry,
            contracts.skillsValidation,
            contracts.networkConnections
        );
        await achievementNFTs.waitForDeployment();
        contracts.achievementNFTs = await achievementNFTs.getAddress();

        // Setup permissions
        await profileRegistry.addAuthorizedVerifier(contracts.cvRegistry);
        await profileRegistry.addAuthorizedVerifier(contracts.skillsValidation);
        await cvRegistry.addAuthorizedVerifier(contracts.achievementNFTs);
        await skillsValidation.addValidator(validator.address, ["JavaScript", "Blockchain"]);
    });

    describe("Complete User Journey", function () {
        it("Should complete full user onboarding flow", async function () {
            // 1. Create profile
            await profileRegistry.connect(user1).createProfile(
                "John Doe",
                "john@example.com",
                "QmTestHash1234567890123456789012345678901"
            );

            expect(await profileRegistry.isRegistered(user1.address)).to.be.true;

            // 2. Add skills
            await profileRegistry.connect(user1).addSkill("JavaScript", 85);
            await profileRegistry.connect(user1).addSkill("Blockchain", 75);

            const skills = await profileRegistry.getUserSkills(user1.address);
            expect(skills).to.include("JavaScript");
            expect(skills).to.include("Blockchain");

            // 3. Publish CV
            await cvRegistry.connect(user1).publishCV(
                "QmCVHash1234567890123456789012345678901234",
                ethers.keccak256(ethers.toUtf8Bytes("CV Content")),
                {
                    name: "John Doe",
                    title: "Blockchain Developer",
                    skills: ["JavaScript", "Blockchain"],
                    experienceYears: 5,
                    location: "Remote"
                }
            );

            const currentCV = await cvRegistry.getCurrentCV(user1.address);
            expect(currentCV).to.equal("QmCVHash1234567890123456789012345678901234");

            // 4. Check achievements
            await achievementNFTs.checkAndMintAchievements(user1.address);
            
            const achievements = await achievementNFTs.getUserAchievements(user1.address);
            expect(achievements.length).to.be.greaterThan(0);

            // 5. Verify skill
            await skillsValidation.connect(validator).certifySkill(
                user1.address,
                "JavaScript",
                85,
                "QmEvidenceHash1234567890123456789012345678"
            );

            const certifications = await skillsValidation.getUserActiveCertifications(user1.address);
            expect(certifications.length).to.equal(1);
            expect(certifications[0].skillName).to.equal("JavaScript");
        });

        it("Should handle networking flow", async function () {
            // Create second user profile
            await profileRegistry.connect(user2).createProfile(
                "Jane Smith",
                "jane@example.com",
                "QmTestHash2234567890123456789012345678902"
            );

            // Send connection request
            await networkConnections.connect(user1).sendConnectionRequest(
                user2.address,
                "Let's connect on W3RK!"
            );

            const pendingRequests = await networkConnections.getPendingRequests(user2.address);
            expect(pendingRequests.length).to.equal(1);
            expect(pendingRequests[0].requester).to.equal(user1.address);

            // Accept connection
            await networkConnections.connect(user2).acceptConnectionRequest(user1.address);

            expect(await networkConnections.areConnected(user1.address, user2.address)).to.be.true;
            expect(await networkConnections.getConnectionCount(user1.address)).to.equal(1);
            expect(await networkConnections.getConnectionCount(user2.address)).to.equal(1);

            // Endorse skill
            await networkConnections.connect(user2).endorseSkill(
                user1.address,
                "JavaScript",
                "Great JavaScript developer!"
            );

            const endorsements = await networkConnections.getUserEndorsements(user1.address);
            expect(endorsements.length).to.equal(1);
            expect(endorsements[0].skillName).to.equal("JavaScript");
        });

        it("Should track reputation correctly", async function () {
            const profile = await profileRegistry.getProfile(user1.address);
            expect(profile.reputationScore).to.be.greaterThan(0);
        });
    });

    describe("Security and Access Controls", function () {
        it("Should prevent unauthorized actions", async function () {
            // Non-validator trying to certify skill
            await expect(
                skillsValidation.connect(user2).certifySkill(
                    user1.address,
                    "JavaScript",
                    90,
                    "QmFakeEvidence"
                )
            ).to.be.revertedWith("SkillsValidation: Not an active validator");

            // Trying to connect to non-registered user
            const [nonUser] = await ethers.getSigners();
            await expect(
                networkConnections.connect(user1).sendConnectionRequest(
                    nonUser.address,
                    "Connect?"
                )
            ).to.be.revertedWith("NetworkConnections: Target user not registered");
        });

        it("Should handle pausing correctly", async function () {
            await profileRegistry.pause();
            
            await expect(
                profileRegistry.connect(user1).addSkill("Python", 80)
            ).to.be.revertedWith("Pausable: paused");

            await profileRegistry.unpause();
            
            // Should work after unpause
            await expect(
                profileRegistry.connect(user1).addSkill("Python", 80)
            ).not.to.be.reverted;
        });
    });
});