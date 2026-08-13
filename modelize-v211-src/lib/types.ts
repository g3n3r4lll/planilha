export type InlineImage = {
  data: string;
  mimeType: string;
  label: string;
};

export type GarmentFeatureLock = {
  feature: string;
  observedState: string;
  mustPreserve: string;
  forbiddenMutations: string[];
};

export type MaterialEvidence = {
  confidence: "high" | "medium" | "low";
  observableSurface: string[];
  safeMacroClaims: string[];
  doNotInfer: string[];
};

export type GarmentDNA = {
  category: string;
  primaryColor: string;
  secondaryColors: string[];
  colorTemperature: string;
  material: string;
  texture: string;
  drape: string;
  pattern: string;
  cut: string;
  length: string;
  pockets: string[];
  closures: string[];
  details: string[];
  visibleFeaturesToShow: string[];
  concealmentRisks: string[];
  immutableRules: string[];
  criticalFeatureLocks: GarmentFeatureLock[];
  confidentlyAbsentFeatures: string[];
  uncertainties: string[];
  materialEvidence: MaterialEvidence;
};

export type ManualInstructionResolution = {
  supplied: boolean;
  safeDirective: string;
  modelPreferences: string[];
  scenePreferences: string[];
  posePreferences: string[];
  stylingPreferences: string[];
  preservationEmphasis: string[];
  blockedRequests: string[];
};

export type CreativeShot = {
  slot: number;
  name: string;
  commercialPurpose: string;
  poseFamily: "standing" | "walking" | "turning" | "seated" | "leaning" | "detail";
  pose: string;
  biomechanics: string;
  camera: string;
  framing: string;
  expression: string;
  orientation: "front" | "front-three-quarter" | "profile" | "rear-three-quarter" | "rear";
  productFeaturesToShow: string[];
  avoid: string[];
};

export type CreativePlan = {
  campaignConcept: string;
  visualMood: string;
  productPriority: string;
  modelBrief: string;
  complementaryStyling: {
    items: string[];
    colorLogic: string;
    stylingRules: string[];
  };
  scene: {
    environment: string;
    backgroundColor: string;
    backgroundTone: string;
    contrastStrategy: string;
    floor: string;
    props: string[];
    avoid: string[];
  };
  lighting: {
    setup: string;
    direction: string;
    softness: string;
    colorTemperature: string;
    shadowBehavior: string;
  };
  cameraLanguage: string;
  lockedCampaignRules: string[];
  shots: CreativeShot[];
};

export type ContentPackage = {
  garmentPtBr: {
    category: string;
    color: string;
    material: string;
    fit: string;
    length: string;
    summary: string;
    keyFeatures: string[];
    confirmedAbsences: string[];
  };
  creativePtBr: {
    concept: string;
    visualMood: string;
    model: string;
    styling: string;
    scene: string;
    lighting: string;
    shots: Array<{ slot: number; name: string; purpose: string; pose: string }>;
    macro: { name: string; purpose: string; materialReading: string };
  };
  copySeo: {
    productTitle: string;
    shortDescription: string;
    ecommerceDescription: string;
    sellingPoints: string[];
    instagramCaption: string;
    hashtags: string[];
    metaTitle: string;
    metaDescription: string;
    imageAltTexts: string[];
  };
};

export type MasterQC = {
  garmentFidelityScore: number;
  colorScore: number;
  constructionScore: number;
  compositionScore: number;
  poseNaturalnessScore: number;
  productReadabilityScore: number;
  immutableViolations: string[];
  failures: string[];
  correctionInstruction: string;
};

export type SecondaryQC = {
  identityScore: number;
  garmentFidelityScore: number;
  studioScore: number;
  compositionScore: number;
  poseExecutionScore: number;
  poseNaturalnessScore: number;
  productReadabilityScore: number;
  campaignDiversityScore: number;
  immutableViolations: string[];
  failures: string[];
  correctionInstruction: string;
};

export type MacroQC = {
  materialFidelityScore: number;
  textureFidelityScore: number;
  colorScore: number;
  macroRealismScore: number;
  evidenceConfidenceScore: number;
  immutableViolations: string[];
  failures: string[];
  correctionInstruction: string;
};

export type ShotKey = "master" | "shot2" | "shot3" | "shot4" | "shot5" | "macro";

export type ShotResult = {
  key: ShotKey;
  label: string;
  image: { data: string; mimeType: string };
  attempt: number;
  passed: boolean;
  qc: MasterQC | SecondaryQC | MacroQC;
};

export type PipelineEvent =
  | { type: "stage"; stage: string; message: string; progress: number }
  | { type: "dna"; dna: GarmentDNA; rearVerified: boolean }
  | { type: "manual"; resolution: ManualInstructionResolution }
  | { type: "creative"; plan: CreativePlan }
  | { type: "content"; content: ContentPackage }
  | { type: "attempt"; shot: ShotKey; attempt: number; max: number; message: string }
  | { type: "shot"; shot: ShotResult }
  | { type: "complete"; shots: number; approvedShots: number; failedShots: number; generations: number; verifications: number }
  | { type: "error"; message: string };
