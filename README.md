# Skin Atelier – AI-Based Skincare Product Recommendation System

**Skin Atelier** is an AI-powered mobile application developed to help users understand their skin type and discover suitable skincare products through facial image analysis, personalised questionnaires and product recommendations.

The application combines machine learning and skincare product information to support more informed skincare decisions.

## Project Overview

Skin Atelier integrates an AI-based skin type classification model with a personalised skincare recommendation system. Users can perform facial scans, complete a skincare questionnaire and explore products based on their skin profiles and preferences.

## Key Features

- **AI Facial Skin Analysis** – Classifies facial skin type into Dry, Oily, Normal and Combination.
- **Skin Profile Questionnaire** – Collects skin concerns, sensitivity, skincare routines and personal preferences.
- **Personalised Product Recommendations** – Ranks skincare products using questionnaire responses and eligible AI skin-type predictions.
- **Ingredient Analysis** – Provides information about skincare product ingredients.
- **Product Comparison** – Helps users compare different skincare products.
- **Scan History** – Stores previous facial scan records.
- **Skin Profile Dashboard** – Displays personal skincare information and scan summaries.

## AI Model Information

Skin Atelier uses a Convolutional Neural Network (CNN) trained using PyTorch for four-class skin type classification.

| Classification | Description |
|---|---|
| Dry | Dry skin |
| Oily | Oily skin |
| Normal | Normal skin |
| Combination | Combination skin |

The trained model is exported to ONNX format and integrated into the Flutter application.

### Model Evaluation Results

| Evaluation Metric | Result |
|---|---:|
| Test Accuracy | 87.01% |
| Macro F1-Score | 85.34% |
| Weighted F1-Score | 87.09% |
| Test Images | 408 |

**Note:** These results represent skin-type classification performance on the test dataset, not the accuracy of skincare product recommendations.

## Technologies Used

| Technology | Purpose |
|---|---|
| Flutter | Mobile application development |
| Dart | Application programming language |
| Python | AI model development |
| PyTorch | CNN model training |
| ONNX Runtime | AI model deployment |
| Google ML Kit | Facial detection |
| JSON | Skincare product dataset |
| Git & GitHub | Version control and project hosting |
| VS Code | Development environment |

## Dataset

The project uses a prepared facial skin-type classification dataset organised into four categories:

- Dry
- Oily
- Normal
- Combination

The skincare product catalogue contains product information sourced from Watsons Malaysia.

## Installation Guide

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio or VS Code
- Android device or emulator

### 1. Clone the Repository

```bash
git clone https://github.com/njihahnazir/Skin-AI-Detection.git
```

### 2. Navigate to the Project Directory

```bash
cd Skin-AI-Detection
```

### 3. Install Dependencies

```bash
flutter pub get
```

### 4. Run the Application

```bash
flutter run
```

## AI Model Location

The ONNX model is included in the project:

```text
assets/
└── models/
    └── skinai_skin_type_v2.onnx
```

## Project Structure

```text
skinai_app/
├── android/
├── assets/
│   ├── data/
│   ├── icon/
│   └── models/
├── ios/
├── lib/
│   ├── app/
│   ├── core/
│   ├── features/
│   ├── models/
│   └── services/
├── test/
├── pubspec.yaml
└── README.md
```

## Project Information

**Project Name:** Skin Atelier

**Project Title:** AI-Based Skincare Product Recommendation System with Ingredient Analysis and Product Comparison

**Project Type:** Workshop II

**Platform:** Android Mobile Application

**Repository:** https://github.com/njihahnazir/Skin-AI-Detection

---

*Developed as an academic project for Workshop II.*