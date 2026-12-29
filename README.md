# DermaAI - Intelligent Skin Lesion Analysis System

AI-Powered Dermatology Screening System with Monte Carlo Dropout Uncertainty & Explainable AI

[Quick Start](#quick-start) | [Features](#features) | [Model Performance](#model-performance) | [Architecture](#architecture) | [Usage](#usage)

---

## Table of Contents

- [What is DermaAI?](#what-is-dermaai)
- [Key Features](#features)
- [Quick Start](#quick-start)
- [System Architecture](#architecture)
- [Model Performance](#model-performance)
- [Complete User Flow](#complete-user-flow)
- [Dataset & Training](#dataset-training)
- [Uncertainty & Triage](#uncertainty-triage)
- [Explainable AI (XAI)](#explainable-ai-xai)
- [Technology Stack](#technology-stack)
- [API Documentation](#api-documentation)
- [Database Schema](#database-schema)

---

## What is DermaAI?

DermaAI is a full-stack AI-powered skin lesion screening system that combines:

- Deep Learning: DenseNet121 trained on 10,015 HAM10000 dermoscopy images
- Monte Carlo Dropout: Uncertainty estimation with 50 stochastic forward passes
- Smart Triage: Automatic GREEN/YELLOW/RED classification based on uncertainty
- Explainable AI: Grad-CAM & LIME visualizations showing what the model sees
- Doctor Review Workflow: Auto-assignment to dermatologists with priority queue
- Secure & Role-Based: Patient, Dermatologist, and Admin roles with RLS

### Problem We Solve

Long wait times for dermatologist appointments mean potential skin cancers go undetected. DermaAI provides:

- Instant AI screening - Get results in seconds  
- Confidence scoring - Know when to see a doctor urgently  
- Visual explanations - Understand why the AI made its decision  
- Smart doctor routing - High-risk cases automatically queued  

---

## Features

### AI-Powered Classification
7 Skin Condition Types: 
- Actinic keratosis (akiec)
- Basal cell carcinoma (bcc)
- Benign keratosis (bkl)
- Dermatofibroma (df)
- Melanoma (mel) 
- Melanocytic nevi (nv)
- Vascular lesions (vasc)

### Uncertainty Estimation
- Monte Carlo Dropout with T=50 passes
- Standard deviation of predicted-class probability
- Entropy & mutual information metrics
- Triage threshold: GREEN ≤ 0.0486, RED ≥ 0.0737

### Automatic Triage System
| Color | Meaning | Action |
|-------|---------|--------|
| GREEN | Confident (94%+ accuracy) | Routine follow-up |
| YELLOW | Somewhat uncertain (80% accuracy) | Dermatologist review recommended |
| RED | Very uncertain (56% accuracy) | Urgent referral required |

### Explainable AI
- Grad-CAM: Gradient-weighted heatmaps showing focus regions
- LIME: Superpixel importance with positive/negative contributions

### Multi-Role System
- Patients: Upload images, view results, request reviews
- Dermatologists: Review queue, submit clinical opinions, case management
- Admins: User management, system settings, audit logs

---

## Quick Start

### Prerequisites

- Python 3.10 (conda environment recommended)
- Node.js 24+ and npm
- Supabase Account (free tier works)

### Step 1: Clone & Setup

```bash
git clone <repository-url>
cd project-revival
```

### Step 2: Setup ML Service

```bash
# Activate your conda environment
conda activate gpu_env  # or your environment name

# Navigate to ML service
cd ML_Part

# Install dependencies
pip install -r requirements.txt

# Start ML service
python -m uvicorn api.main:app --host 0.0.0.0 --port 7860
```

Test ML Service:
```bash
curl http://localhost:7860/health
# Should return: {"status":"ok","classes":[...]}
```

### Step 3: Setup Web Application

```bash
# In project root
npm install

# Configure environment variables
cp .env.example .env
# Edit .env and add your Supabase credentials

# Start development server
npm run dev
```

Access Application:
Open http://localhost:8080 in your browser

### Step 4: Create First Admin User

1. Register a user via the web interface
2. Go to Supabase SQL Editor
3. Run:
```sql
SELECT assign_role('[user-id]', 'admin');
```

---

## Architecture

### System Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                         BROWSER (React SPA)                      │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌───────────┐ │
│  │  Patient   │  │Dermatologist│  │   Admin    │  │TanStack   │ │
│  │ Dashboard  │  │   Queue     │  │  Settings  │  │  Router   │ │
│  └────────────┘  └────────────┘  └────────────┘  └───────────┘ │
│         │                │                │             │         │
│         └────────────────┴────────────────┴─────────────┘         │
│                              │                                     │
│                    ┌─────────▼──────────┐                        │
│                    │   AppContext.tsx   │                        │
│                    │  (Supabase Client) │                        │
│                    └─────────┬──────────┘                        │
└──────────────────────────────┼──────────────────────────────────┘
                               │
                ┌──────────────┴──────────────┐
                │                             │
        ┌───────▼────────┐          ┌────────▼────────┐
        │  TanStack      │          │   Supabase      │
        │  Server Fns    │◄─────────┤   (Cloud)       │
        │                │          │                  │
        │ • analyzeScan  │          │ • PostgreSQL DB │
        │ • explainLime  │          │ • Auth (JWT)    │
        │ • explainGrad  │          │ • Storage       │
        └───────┬────────┘          │ • RLS Policies  │
                │                   └─────────────────┘
                │
        ┌───────▼────────────────┐
        │   FastAPI ML Service   │
        │   (Port 7860)          │
        │                        │
        │ ┌────────────────────┐ │
        │ │ DenseNet121        │ │
        │ │ + MC Dropout       │ │
        │ │ (27MB checkpoint)  │ │
        │ └────────────────────┘ │
        │                        │
        │ ┌──────────┬──────────┐│
        │ │ Grad-CAM │   LIME   ││
        │ └──────────┴──────────┘│
        └────────────────────────┘
```

### Data Flow

```mermaid
sequenceDiagram
    participant P as Patient
    participant W as Web App
    participant S as Server Fn
    participant ML as ML Service
    participant DB as Supabase

    P->>W: Upload image
    W->>DB: Store in scan-images bucket
    W->>S: analyzeScan(scanId)
    S->>DB: Mark as "analyzing"
    S->>DB: Download image
    S->>ML: POST /predict
    ML->>ML: 50 MC Dropout passes
    ML-->>S: Prediction + triage
    S->>DB: Save results
    S->>ML: POST /explain/gradcam
    ML-->>S: Heatmap images
    S->>DB: Store in heatmaps bucket
    S->>ML: POST /explain/lime
    ML-->>S: Superpixel explanation
    S->>DB: Store explanation
    S-->>W: Complete results
    W->>P: Display result + XAI
```

---

## Model Performance

### Dataset: HAM10000

![Class Distribution](ML_Part/figures/eda/class_distribution.png)

10,015 dermoscopy images - 7 classes - Lesion-level split

| Split | Images | Lesions | Purpose |
|-------|--------|---------|---------|
| **Train** | 6,007 (60%) | 4,482 | Model training |
| **Validation** | 1,994 (20%) | 1,493 | Threshold tuning |
| **Test** | 2,014 (20%) | 1,495 | Final evaluation |

### Training Results

![Training Curves](ML_Part/figures/densenet121_training/lesion_training_curves.png)

DenseNet121 + Dropout Fine-tuning

| Metric | Value |
|--------|-------|
| Test Accuracy | 81.23% |
| Macro F1 | 65.67% |
| Training Epochs | 17 (early stopping) |
| GPU | NVIDIA RTX 3050 6GB |

### Confusion Matrix

![Confusion Matrix](ML_Part/figures/uncertainty/confusion_matrix.png)

Most confused pairs: nv - mel (benign nevi vs melanoma)

### Per-Class Performance

| Class | Precision | Recall | F1-Score | Support |
|-------|-----------|--------|----------|---------|
| akiec | 0.52 | 0.65 | 0.58 | 68 |
| bcc | 0.63 | 0.78 | 0.70 | 100 |
| bkl | 0.67 | 0.72 | 0.69 | 205 |
| df | 0.50 | 0.32 | 0.39 | 22 |
| mel | 0.55 | 0.65 | 0.60 | 222 |
| nv | 0.94 | 0.87 | 0.90 | 1,363 |
| vasc | 0.59 | 1.00 | 0.74 | 34 |

---

## Uncertainty & Triage

### How It Works

Monte Carlo Dropout:
1. Keep dropout active during inference
2. Run 50 forward passes with different masks
3. Measure standard deviation of predicted-class probability
4. Higher std = more uncertain

![Uncertainty Histogram](ML_Part/figures/uncertainty/uncertainty_histogram_triage.png)

Uncertainty distribution by triage zone

### Triage Performance (Test Set)

![Triage Zones](ML_Part/figures/uncertainty/triage_zones_test.png)

| Zone | Images | % of Total | Accuracy | 95% CI | Errors Captured |
|------|--------|------------|----------|--------|-----------------|
| GREEN | 996 | 49.5% | 93.98% | [92.3%, 95.3%] | 15.9% |
| YELLOW | 525 | 26.1% | 80.38% | [76.8%, 83.6%] | 27.2% |
| RED | 493 | 24.5% | 56.39% | [52.0%, 60.7%] | 56.9% |

Key Insight: 56.9% of all errors fall in RED zone - High-risk cases correctly flagged!

### Melanoma Safety Rule

Special Protection: Even if confidence is high (GREEN), if melanoma probability >= 3%, downgrade to YELLOW.

Result: Only 5 out of 78 misclassified melanomas ended up in GREEN zone (93.6% caught).

---

## Explainable AI (XAI)

### Grad-CAM (Gradient-weighted Class Activation Mapping)

Shows which regions the model focused on using gradient information.

![Grad-CAM Example](ML_Part/figures/xai/gradcam_image_mel.png)

Melanoma case: Model focuses on irregular pigmentation

How it works:
1. Forward pass through model
2. Backpropagate from predicted class
3. Weight feature maps by gradients
4. Upsample and overlay on original

### LIME (Local Interpretable Model-agnostic Explanations)

Shows which superpixels contributed positively or negatively to the prediction.

![LIME 100 samples](ML_Part/figures/xai/lime_image_nv_100.png)

Benign nevus: Green regions support the prediction

Configuration:
- Superpixels: 50 (SLIC segmentation)
- Samples: 100 (fast) or 500 (detailed)
- Features shown: Top 5 (positive) or top 10 (pos/neg)

---

## Complete User Flow

### Patient Journey

```
Register - Create account with email & password
  |
Login - JWT authentication
  |
Upload Image - Select JPG/PNG file (<=10MB)
  - File validation
  - Progress bar
  |
AI Analysis (automatic)
  - Predict (120s timeout)
  - Grad-CAM generation
  - LIME generation
  |
View Results
  - Class name
  - Confidence %
  - Triage color
  - Probability bars
  - Grad-CAM overlay
  - LIME explanation
  |
  |- GREEN - [Request Review] button (optional)
  |
  |- YELLOW/RED - Auto-assigned to dermatologist
```

### Dermatologist Workflow

```
Login - Dermatologist role
  |
Review Queue (sorted)
  - Urgent (RED) - first
  - Standard (YELLOW)
  - Routine (GREEN)
  |
Open Case
  - Auto-marks as "seen"
  - View AI prediction
  - View Grad-CAM & LIME
  - See patient demographics
  |
Submit Clinical Opinion
  - Diagnosis text
  - Additional notes
  - Recommendations
  - [Save Draft] or [Submit]
  |
  - Patient can view opinion in history
```

### Admin Dashboard

```
Login - Admin role (SQL-assigned)
  |
  |- Users Management
  |    - List all users
  |    - Toggle active/inactive
  |    - View statistics
  |
  |- System Settings
  |    - Confidence threshold slider
  |    - Default XAI method
  |
  |- Audit Logs
       - Last 500 events
       - User actions
       - Timestamps
```

---

## Technology Stack

### Machine Learning
| Component | Technology |
|-----------|------------|
| Framework | PyTorch 2.5.1 |
| Architecture | DenseNet121 (pretrained on ImageNet) |
| Uncertainty | Monte Carlo Dropout (T=50) |
| XAI | Grad-CAM (pure PyTorch), LIME (lime library) |
| Segmentation | SLIC (scikit-image) |

### Backend
| Component | Technology |
|-----------|------------|
| API Framework | FastAPI 0.162 |
| Server | Uvicorn (ASGI) |
| Database | PostgreSQL (Supabase) |
| Auth | JWT + bcrypt (Supabase Auth) |
| Storage | S3-compatible (Supabase Storage) |
| ORM | Supabase JS Client |

### Frontend
| Component | Technology |
|-----------|------------|
| Framework | React 19 |
| Language | TypeScript 5.8 |
| Routing | TanStack Router 1.170 |
| State | TanStack React Query 5.101 |
| Server Functions | TanStack Start 1.168 |
| UI Components | Radix UI + Tailwind CSS v4 |
| Charts | Recharts 2.15 |
| Build Tool | Vite 8.1 |

---

## API Documentation

### ML Service Endpoints

#### GET /health
Health check endpoint.

Response:
```json
{
  "status": "ok",
  "classes": ["akiec", "bcc", "bkl", "df", "mel", "nv", "vasc"]
}
```

#### POST /predict
Analyze a skin lesion image.

Request:
- Content-Type: multipart/form-data
- Body: file (image file)

Response:
```json
{
  "class_name": "nv",
  "class_index": 5,
  "confidence": 0.876,
  "uncertainty": 0.032,
  "mutual_info": 0.014,
  "entropy": 0.251,
  "triage": "GREEN",
  "message": "Model is confident. Routine follow-up.",
  "probabilities": {
    "akiec": 0.01,
    "bcc": 0.02,
    "bkl": 0.03,
    "df": 0.01,
    "mel": 0.05,
    "nv": 0.876,
    "vasc": 0.004
  }
}
```

#### POST /explain/gradcam
Generate Grad-CAM heatmap.

Request:
- Content-Type: multipart/form-data
- Body: 
  - file (image file)
  - target (optional class code)

Response:
```json
{
  "class_name": "nv",
  "probability": 0.876,
  "original": "data:image/png;base64,...",
  "heatmap_only": "data:image/png;base64,...",
  "overlay": "data:image/png;base64,..."
}
```

#### POST /explain/lime
Generate LIME superpixel explanation.

Request:
- Content-Type: multipart/form-data
- Body:
  - file (image file)
  - target (optional class code)
  - num_samples (100 or 500)

Response:
```json
{
  "class_name": "nv",
  "probability": 0.876,
  "seconds": 12.4,
  "num_samples": 100,
  "original": "data:image/png;base64,...",
  "positive_overlay": "data:image/png;base64,...",
  "pos_neg_overlay": "data:image/png;base64,..."
}
```

---

## Database Schema

### Tables Overview

```sql
-- User & Auth
profiles           -- User display data (name, email, status)
user_roles         -- Authoritative role assignments
patients           -- Patient-specific data (age, sex)

-- Core Workflow
scans              -- Uploaded images + ML results
reports            -- Dermatologist reviews

-- System
system_logs        -- Audit trail
system_settings    -- Configuration (threshold, etc.)
```

### Key Relationships

```
profiles (1) ──< (∞) scans
                     │
                     ├─ (1) patients
                     │
                     └─ (∞) reports
```

### Row-Level Security (RLS)

| Role | scans | reports | profiles |
|------|-------|---------|----------|
| Patient | Own scans only | Own reports | Own profile |
| Dermatologist | Analyzed scans | Assigned cases | Read all |
| Admin | All scans | All reports | All profiles |

---

## Key Concepts

### Monte Carlo Dropout
Traditional neural networks give a single prediction. MC Dropout treats the network as Bayesian by:
1. Keeping dropout active during inference
2. Running multiple passes (T=50)
3. Measuring variance across passes

High variance = Model is uncertain = Flag for review

### Triage Thresholds
Thresholds are fitted on validation set only using 5-fold GroupKFold cross-validation:
- GREEN: std_pred <= 0.0486 - 95% accuracy target
- RED: std_pred >= 0.0737 - 60% accuracy target
- YELLOW: Everything in between

### Lesion-Level Split
Images from the same lesion (identified by lesion_id) always stay in the same split. This prevents data leakage where the model sees similar images in both train and test.

---

## Project Structure

```
project-revival/
|- ML_Part/                    # Machine Learning Service
|   |- api/
|   |   - main.py            # FastAPI application
|   |- model/
|   |   |- densenet121_ham10000_lesion_dropout.pt  # 27MB checkpoint
|   |   - class_mapping.json
|   |- uncertainty/
|   |   |- predictor.py       # MC Dropout wrapper
|   |   |- triage.py          # Triage logic
|   |   - triage_config.json # Frozen thresholds
|   |- src/xai/
|   |   |- gradcam.py         # Grad-CAM implementation
|   |   - lime_explain.py    # LIME wrapper
|   |- figures/               # Training results & plots
|   |- Dockerfile             # Docker deployment
|   - requirements.txt       # Python dependencies
|
|- src/                       # Web Application
|   |- routes/                # TanStack Router pages
|   |   |- patient/           # Patient dashboard
|   |   |- dermatologist/     # Doctor queue
|   |   - admin/             # Admin panel
|   |- components/            # React components
|   |- lib/
|   |   |- ml.functions.ts    # Server functions
|   |   |- model-analysis.server.ts
|   |   - review-queue.ts    # Queue logic
|   |- context/
|   |   - AppContext.tsx     # Global state
|   - integrations/supabase/ # Database client
|
|- supabase/migrations/       # Database schema
|- package.json               # Node dependencies
- vite.config.ts            # Build configuration
```

---

## Security Features

- JWT Authentication - Supabase Auth with bcrypt  
- Row-Level Security - PostgreSQL RLS policies  
- Role-Based Access - Patient / Dermatologist / Admin  
- Private Storage - Signed URLs with 1-hour expiry  
- Server-Only ML Calls - API tokens never reach browser  
- SQL Injection Protection - Parameterized queries  
- CORS Restrictions - Whitelist only trusted origins  

---

## Contributing

This is an educational project demonstrating:
- Full-stack ML deployment
- Uncertainty quantification in medical AI
- Explainable AI techniques
- Role-based healthcare workflows

---

## License

MIT License - See LICENSE file for details

---

## Acknowledgments

- Dataset: HAM10000 by Tschandl et al. (2018)
- Architecture: DenseNet121 by Huang et al. (2017)
- MC Dropout: Gal & Ghahramani (2016)
- Grad-CAM: Selvaraju et al. (2017)
- LIME: Ribeiro et al. (2016)

---

Built for advancing accessible dermatology screening

[Back to Top](#dermaai---intelligent-skin-lesion-analysis-system)
