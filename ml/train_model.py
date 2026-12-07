import json
from pathlib import Path

import numpy as np
import tensorflow as tf
from sklearn.model_selection import train_test_split
from sklearn.metrics import accuracy_score, roc_auc_score

# Reproducibility
np.random.seed(42)
tf.random.set_seed(42)

OUTPUT_DIR = Path("assets/models")
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

print("Generating synthetic task training dataset...")

# 20,000 generated task examples
N = 20000

priority = np.random.randint(0, 3, N)
subject = np.random.randint(0, 6, N)
days_remaining = np.random.uniform(-14, 30, N)
completion_history = np.random.uniform(0, 1, N)

# Normalize inputs to the range expected by the Flutter app.
X = np.column_stack([
    priority / 2.0,
    subject / 5.0,
    np.clip(days_remaining, -30, 30) / 30.0,
    completion_history
]).astype(np.float32)

# Generate probabilistic training labels.
# This provides varied examples for supervised model training.
subject_effects = np.array([0.15, 0.05, -0.10, 0.10, -0.05, 0.0])

logits = (
    -0.25
    + 0.65 * (priority / 2.0)
    + 1.00 * (np.clip(days_remaining, -30, 30) / 30.0)
    + 2.20 * (completion_history - 0.5)
    + subject_effects[subject]
)

probabilities = 1.0 / (1.0 + np.exp(-logits))
y = np.random.binomial(1, probabilities).astype(np.float32)

X_train, X_test, y_train, y_test = train_test_split(
    X,
    y,
    test_size=0.20,
    random_state=42,
    stratify=y
)

print("Building neural network...")

model = tf.keras.Sequential([
    tf.keras.layers.Input(shape=(4,), name="task_features"),
    tf.keras.layers.Dense(16, activation="relu"),
    tf.keras.layers.Dense(8, activation="relu"),
    tf.keras.layers.Dense(1, activation="sigmoid", name="completion_probability")
])

model.compile(
    optimizer=tf.keras.optimizers.Adam(learning_rate=0.001),
    loss="binary_crossentropy",
    metrics=["accuracy", tf.keras.metrics.AUC(name="auc")]
)

print("Training model...")

model.fit(
    X_train,
    y_train,
    epochs=35,
    batch_size=64,
    validation_split=0.15,
    verbose=1,
    callbacks=[
        tf.keras.callbacks.EarlyStopping(
            monitor="val_loss",
            patience=5,
            restore_best_weights=True
        )
    ]
)

print("\nEvaluating model...")

test_probabilities = model.predict(X_test, verbose=0).flatten()
test_predictions = (test_probabilities >= 0.5).astype(int)

print("Test accuracy:", round(
    accuracy_score(y_test, test_predictions), 4
))
print("Test ROC-AUC:", round(
    roc_auc_score(y_test, test_probabilities), 4
))

print("\nConverting trained model to TensorFlow Lite...")

converter = tf.lite.TFLiteConverter.from_keras_model(model)
tflite_model = converter.convert()

model_path = OUTPUT_DIR / "task_completion_model.tflite"
model_path.write_bytes(tflite_model)

metadata = {
    "model_name": "StudyFlow Task Completion Predictor",
    "training_examples": N,
    "input_features": [
        "priority_normalized",
        "subject_normalized",
        "days_remaining_normalized",
        "completion_history"
    ],
    "priority_mapping": {
        "Low": 0,
        "Medium": 1,
        "High": 2
    },
    "subject_mapping": {
        "Programming": 0,
        "Mathematics": 1,
        "Database Systems": 2,
        "Data Structures": 3,
        "Computer Networks": 4,
        "Other": 5
    },
    "normalization": {
        "priority": "value / 2",
        "subject": "value / 5",
        "days_remaining": "clip(value, -30, 30) / 30",
        "completion_history": "value between 0 and 1"
    },
    "output": "Probability of on-time completion"
}

(OUTPUT_DIR / "model_metadata.json").write_text(
    json.dumps(metadata, indent=2)
)

print("\nSUCCESS!")
print("Model saved to:", model_path)
print("Model size:", round(model_path.stat().st_size / 1024, 2), "KB")
print("Metadata saved to:", OUTPUT_DIR / "model_metadata.json")
