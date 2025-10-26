# W3RK Smart Contracts 🚀

## Plataforma Profesional Descentralizada

W3rk es una red profesional descentralizada que combina AI agents de ASI Alliance con tecnología Web3 para crear perfiles profesionales verificables y dinámicos.

## 📋 Contratos Implementados

### 🆔 ProfileRegistry.sol
- **Propósito**: Registro principal de perfiles profesionales con wallets
- **Características**: 
  - Gestión completa de perfiles con identidad Web3
  - Sistema de skills con verificación
  - Puntuación de reputación dinámica
  - Integración IPFS para datos de perfil

### 📄 CVRegistry.sol  
- **Propósito**: Gestión de CVs con IPFS y verificación blockchain
- **Características**:
  - Almacenamiento inmutable en IPFS
  - Verificación de autenticidad con hashes
  - Control de versiones de CVs
  - Sistema multi-verificador

### 🎯 SkillsValidation.sol
- **Propósito**: Sistema avanzado de certificación de skills
- **Características**:
  - Red de validadores especializados
  - Certificaciones basadas en evidencia IPFS
  - Sistema de reputación para validadores
  - Gestión de skills del ecosistema

### 🤝 NetworkConnections.sol
- **Propósito**: Red social profesional descentralizada
- **Características**:
  - Sistema de solicitudes de conexión
  - Endorsements entre conexiones
  - Bloqueo/desbloqueo de usuarios
  - Descubrimiento de conexiones mutuas

### 🏆 AchievementNFTs.sol
- **Propósito**: Gamificación con NFTs de logros
- **Características**:
  - 10 tipos de logros automáticos
  - NFTs ERC721 por milestones
  - Integración con todos los contratos
  - Logros progresivos y especiales

## 🏗️ Arquitectura del Sistema

```
contracts-w3rk/
├── contracts/              # Smart contracts principales
│   ├── ProfileRegistry.sol
│   ├── CVRegistry.sol
│   ├── SkillsValidation.sol
│   ├── NetworkConnections.sol
│   └── AchievementNFTs.sol
├── interfaces/             # Interfaces de contratos
│   ├── IProfileRegistry.sol
│   ├── ICVRegistry.sol
│   ├── ISkillsValidation.sol
│   └── INetworkConnections.sol
├── libraries/              # Librerías reutilizables
│   └── W3rkUtils.sol
├── scripts/               # Scripts de despliegue
│   ├── deploy.js
│   └── verify.js
├── test/                  # Tests de integración
├── deployments/           # Datos de despliegue
└── .env.example          # Configuración de ambiente
```

## 🚀 Instalación y Despliegue

### Prerrequisitos
```bash
node >= 18.0.0
npm >= 8.0.0
```

### Instalación
```bash
# Clonar repositorio
git clone <repository-url>
cd contracts-w3rk

# Instalar dependencias
npm install

# Copiar y configurar variables de entorno
cp .env.example .env
# Editar .env con tus claves privadas y URLs
```

### Compilación
```bash
# Compilar contratos
npx hardhat compile
```

### Testing
```bash
# Ejecutar tests
npx hardhat test

# Con coverage
npm run coverage
```

### Despliegue

#### Red Local
```bash
# Terminal 1: Iniciar nodo local
npx hardhat node

# Terminal 2: Desplegar
npx hardhat run scripts/deploy.js --network localhost
```

#### Testnet (Sepolia)
```bash
npx hardhat run scripts/deploy.js --network sepolia
```

#### Mainnet
```bash
npx hardhat run scripts/deploy.js --network mainnet
```

### Verificación
```bash
# Verificar despliegue
npx hardhat run scripts/verify.js --network <network>
```

## 🔧 Configuración de Contratos

### Orden de Despliegue
1. **ProfileRegistry** (base)
2. **CVRegistry** (depende de ProfileRegistry)
3. **SkillsValidation** (depende de ProfileRegistry)  
4. **NetworkConnections** (depende de ProfileRegistry)
5. **AchievementNFTs** (depende de todos los anteriores)

### Permisos Automáticos
El script de despliegue configura automáticamente:
- CVRegistry como verificador autorizado en ProfileRegistry
- SkillsValidation como verificador autorizado en ProfileRegistry
- AchievementNFTs como verificador autorizado en CVRegistry
- Skills iniciales en el sistema de validación

## 🎮 Casos de Uso

### ✅ Flujo Completo de Usuario
1. **Registro**: Usuario conecta wallet y crea perfil
2. **Skills**: Añade skills profesionales
3. **CV**: Publica CV automático generado por AI
4. **Verificación**: Obtiene verificaciones de skills
5. **Networking**: Se conecta con otros profesionales
6. **Logros**: Recibe NFTs por milestones automáticamente

### 🏅 Sistema de Logros
- **Profile Creation**: Primer perfil creado
- **First CV**: Primer CV publicado  
- **Skill Master**: 10+ skills verificadas
- **Network Builder**: 50+ conexiones
- **Influencer**: 100+ conexiones
- **Veteran**: 1 año en plataforma
- **Pioneer**: Primeros 1000 usuarios

### 🔐 Verificación de Autenticidad
```javascript
// Verificar CV por CID e hash
const isValid = await cvRegistry.isValidCV(cid, contentHash);

// Verificar perfil por dirección
const profile = await profileRegistry.getProfile(userAddress);
```

## 🌐 Integración Frontend

### Constantes de Contrato
Después del despliegue, usa el archivo generado:
```javascript
import { W3RK_CONTRACTS } from './deployments/constants-{chainId}.js';

// Usar direcciones de contratos
const profileRegistry = new ethers.Contract(
    W3RK_CONTRACTS.PROFILE_REGISTRY,
    ProfileRegistryABI,
    signer
);
```

### Eventos Importantes
```javascript
// Escuchar creación de perfiles
profileRegistry.on("ProfileCreated", (user, profileId, ipfsHash) => {
    console.log(`Nuevo perfil: ${user}`);
});

// Escuchar logros obtenidos  
achievementNFTs.on("AchievementEarned", (user, tokenId, type, milestone) => {
    console.log(`¡Nuevo logro para ${user}!`);
});
```

## 🔗 Integración ASI Alliance

### AI Agents Compatibles
- **Career Advisor**: Sugiere mejoras de perfil
- **Skills Analyzer**: Valida y sugiere skills
- **Network Connector**: Encuentra conexiones
- **Opportunity Matcher**: Conecta con trabajos

### MeTTa Knowledge Graphs
- Mapeo de skills interdependientes
- Análisis de tendencias del mercado
- Predicciones de demanda laboral
- Optimización automática de perfiles

## 📊 Métricas y Analytics

### Contratos Disponibles
```javascript
// Métricas globales
const totalProfiles = await profileRegistry.getTotalProfiles();
const totalCVs = await cvRegistry.getTotalCVs();  
const totalConnections = await networkConnections.getTotalConnections();
const achievementStats = await achievementNFTs.getAchievementStats();
```

## 🛡️ Seguridad

### Características de Seguridad
- **ReentrancyGuard**: Protección contra ataques de reentrancia
- **Pausable**: Capacidad de pausar contratos en emergencias
- **Ownable**: Control de acceso administrativo
- **Rate Limiting**: Límites en conexiones y requests
- **Input Validation**: Validación exhaustiva de entradas

### Auditoría
- Usar herramientas como Slither, MythX
- Tests de integración completos
- Validación de gas limits
- Verificación de overflows

## 🤝 Contribución

1. Fork del repositorio
2. Crear rama feature (`git checkout -b feature/nueva-funcionalidad`)
3. Commit cambios (`git commit -m 'Añadir nueva funcionalidad'`)
4. Push a rama (`git push origin feature/nueva-funcionalidad`)
5. Crear Pull Request

## 📄 Licencia

MIT License - Ver archivo [LICENSE](LICENSE) para detalles.

## 🆘 Soporte

- **Issues**: [GitHub Issues](https://github.com/DevCristobalvc/contracts-w3rk/issues)
- **Discord**: [W3RK Community](https://discord.gg/w3rk)
- **Docs**: [Documentación Técnica](https://docs.w3rk.com)

---

## 🔥 Próximas Características

- [ ] Sistema de recompensas con tokens ERC20
- [ ] Marketplace de trabajos descentralizado
- [ ] Integración con Lens Protocol
- [ ] Cross-chain deployment (Polygon, BSC)
- [ ] DAO de gobernanza para validadores
- [ ] Staking para verificadores premium

---

*Desarrollado para la plataforma W3RK - El futuro del trabajo descentralizado* ⚡

**¡Únete a la revolución profesional Web3!** 🚀