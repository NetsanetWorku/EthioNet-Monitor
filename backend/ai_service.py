
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline
from sklearn.model_selection import StratifiedKFold, cross_validate, cross_val_predict
from sklearn.metrics import confusion_matrix, classification_report


# =====================================================
# 1. TRAINING DATASET
# =====================================================

# Synthetic examples for development and testing.
# These are NOT real Ethio Telecom customer records.

training_data = [

    # Slow Internet
    ("Internet is very slow", "Slow Internet"),
    ("Websites take too long to open", "Slow Internet"),
    ("My internet speed is very poor", "Slow Internet"),
    ("Downloading files takes a long time", "Slow Internet"),
    ("Videos keep buffering", "Slow Internet"),
    ("Mobile data is extremely slow", "Slow Internet"),
    ("Pages load very slowly", "Slow Internet"),
    ("My internet is slow when browsing", "Slow Internet"),
    ("Online videos are loading slowly", "Slow Internet"),
    ("The download speed is too low", "Slow Internet"),
    ("It takes a long time to download files", "Slow Internet"),
    ("Internet browsing is extremely slow", "Slow Internet"),
    ("Mobile internet speed is poor", "Slow Internet"),
    ("Applications take too long to load online", "Slow Internet"),
    ("I experience very slow data speed", "Slow Internet"),

    # Weak Network Signal
    ("My phone has a weak signal", "Weak Network Signal"),
    ("Network signal is very low", "Weak Network Signal"),
    ("Only one signal bar is showing", "Weak Network Signal"),
    ("Signal strength is poor in my area", "Weak Network Signal"),
    ("I have a weak mobile network signal", "Weak Network Signal"),
    ("My phone receives a very weak signal", "Weak Network Signal"),
    ("The signal is poor inside my house", "Weak Network Signal"),
    ("There are only two signal bars", "Weak Network Signal"),
    ("Mobile signal strength is low", "Weak Network Signal"),
    ("I have poor network reception", "Weak Network Signal"),
    ("The signal becomes weak in my village", "Weak Network Signal"),
    ("My phone struggles to receive a signal", "Weak Network Signal"),
    ("Network reception is very poor", "Weak Network Signal"),
    ("The mobile signal is unstable and weak", "Weak Network Signal"),
    ("I get a weak signal in my office", "Weak Network Signal"),

    # No Network
    ("There is no network coverage", "No Network"),
    ("My phone shows no service", "No Network"),
    ("There is no network connection", "No Network"),
    ("I cannot connect to the mobile network", "No Network"),
    ("Network is unavailable in my area", "No Network"),
    ("My phone displays emergency calls only", "No Network"),
    ("There is no signal at all", "No Network"),
    ("The mobile network is completely unavailable", "No Network"),
    ("My SIM card has no network", "No Network"),
    ("I cannot get any network coverage", "No Network"),
    ("My phone cannot find the network", "No Network"),
    ("There is no mobile service here", "No Network"),
    ("The network disappeared from my phone", "No Network"),
    ("My phone has no service in this location", "No Network"),
    ("I cannot access the mobile network at all", "No Network"),

    # Frequent Disconnection
    ("My internet disconnects frequently", "Frequent Disconnection"),
    ("Mobile data keeps disconnecting", "Frequent Disconnection"),
    ("The network connection drops repeatedly", "Frequent Disconnection"),
    ("Internet connects and disconnects again", "Frequent Disconnection"),
    ("My connection is unstable", "Frequent Disconnection"),
    ("My mobile internet keeps dropping", "Frequent Disconnection"),
    ("The network disconnects several times a day", "Frequent Disconnection"),
    ("My connection keeps going offline", "Frequent Disconnection"),
    ("Internet disconnects while browsing", "Frequent Disconnection"),
    ("The data connection is interrupted repeatedly", "Frequent Disconnection"),
    ("I lose internet connection again and again", "Frequent Disconnection"),
    ("My network connection does not stay connected", "Frequent Disconnection"),
    ("Mobile data turns off unexpectedly", "Frequent Disconnection"),
    ("The internet connection keeps dropping", "Frequent Disconnection"),
    ("I experience repeated network interruptions", "Frequent Disconnection"),

    # Unable to Make Calls
    ("I cannot make phone calls", "Unable to Make Calls"),
    ("Outgoing calls are not working", "Unable to Make Calls"),
    ("My calls fail every time", "Unable to Make Calls"),
    ("I cannot call another phone number", "Unable to Make Calls"),
    ("Voice calls are not connecting", "Unable to Make Calls"),
    ("I cannot make outgoing calls", "Unable to Make Calls"),
    ("Every time I call the phone disconnects", "Unable to Make Calls"),
    ("My phone cannot place a call", "Unable to Make Calls"),
    ("Calls are failing when I dial a number", "Unable to Make Calls"),
    ("I am unable to call anyone", "Unable to Make Calls"),
    ("Outgoing voice calls keep failing", "Unable to Make Calls"),
    ("My calls cannot connect to other numbers", "Unable to Make Calls"),
    ("I have a problem making telephone calls", "Unable to Make Calls"),
    ("The call does not go through", "Unable to Make Calls"),
    ("I cannot connect when making a voice call", "Unable to Make Calls"),
    
    
    # Additional Slow Internet examples
    ("Mobile data is too slow to use social media", "Slow Internet"),
    ("I cannot watch videos because they load slowly", "Slow Internet"),
    ("Browsing the internet takes several minutes", "Slow Internet"),
    ("My internet speed becomes very slow in the evening", "Slow Internet"),
    ("Downloading documents using mobile data is difficult", "Slow Internet"),

    # Additional Weak Network Signal examples
    ("My network bars keep showing very low signal", "Weak Network Signal"),
    ("I receive a weak signal even when I am outdoors", "Weak Network Signal"),
    ("The signal strength is poor around my home", "Weak Network Signal"),
    ("My phone signal is too weak for normal communication", "Weak Network Signal"),
    ("Network reception becomes weak inside buildings", "Weak Network Signal"),

    # Additional No Network examples
    ("My phone says no service when I insert my SIM", "No Network"),
    ("I cannot find any mobile network in this location", "No Network"),
    ("There is completely no mobile coverage in my village", "No Network"),
    ("My phone is unable to register on the network", "No Network"),
    ("The SIM is not receiving any network signal", "No Network"),

    # Additional Frequent Disconnection examples
    ("My mobile data disconnects every few minutes", "Frequent Disconnection"),
    ("The internet connection stops working randomly", "Frequent Disconnection"),
    ("I have to reconnect my mobile data repeatedly", "Frequent Disconnection"),
    ("The network connection drops during online activities", "Frequent Disconnection"),
    ("My internet disconnects and reconnects automatically", "Frequent Disconnection"),

    # Additional Unable to Make Calls examples
    ("I cannot dial numbers using my mobile phone", "Unable to Make Calls"),
    ("When I try to call someone the call fails", "Unable to Make Calls"),
    ("My outgoing calls are automatically disconnected", "Unable to Make Calls"),
    ("I hear no connection when trying to make calls", "Unable to Make Calls"),
    ("My phone cannot connect to outgoing voice calls", "Unable to Make Calls"),

]

# =====================================================
# INDEPENDENT TEST DATASET
# These examples must NOT be added to training_data.
# =====================================================

test_data = [

    ("I wait a long time whenever I open a website", "Slow Internet"),
    ("Streaming movies consumes time because of buffering", "Slow Internet"),
    ("Mobile data cannot load online pages quickly", "Slow Internet"),
    ("My internet is extremely slow when downloading", "Slow Internet"),
    ("Online applications respond very slowly", "Slow Internet"),

    ("The network indicator shows almost no bars", "Weak Network Signal"),
    ("I get poor reception in my workplace", "Weak Network Signal"),
    ("My phone signal is very unstable in this area", "Weak Network Signal"),
    ("The mobile reception inside my house is poor", "Weak Network Signal"),
    ("I can barely receive a network signal", "Weak Network Signal"),

    ("My device cannot detect any available service", "No Network"),
    ("The mobile network is missing completely", "No Network"),
    ("My SIM has stopped connecting to the operator", "No Network"),
    ("There is no cellular service where I live", "No Network"),
    ("My phone only displays emergency service", "No Network"),

    ("I lose my mobile connection several times", "Frequent Disconnection"),
    ("My data connection does not remain stable", "Frequent Disconnection"),
    ("The internet suddenly stops and comes back", "Frequent Disconnection"),
    ("My phone repeatedly loses its data connection", "Frequent Disconnection"),
    ("I experience interruptions whenever I use mobile data", "Frequent Disconnection"),

    ("Calls to other people do not connect", "Unable to Make Calls"),
    ("I cannot reach anyone using the dialer", "Unable to Make Calls"),
    ("The phone fails whenever I try an outgoing call", "Unable to Make Calls"),
    ("My voice calls are unsuccessful", "Unable to Make Calls"),
    ("I cannot establish a telephone connection", "Unable to Make Calls"),
]


# =====================================================
# 2. CREATE THE MACHINE LEARNING MODEL
# =====================================================

def create_model():

    descriptions = [item[0] for item in training_data]
    categories = [item[1] for item in training_data]

    model = Pipeline([
        (
            "tfidf",
            TfidfVectorizer(
                lowercase=True,
                ngram_range=(1, 2),
                strip_accents="unicode",
                sublinear_tf=True
            )
        ),
        (
            "classifier",
            LogisticRegression(
                max_iter=2000,
                class_weight="balanced",
                random_state=42
            )
        )
    ])

    model.fit(descriptions, categories)

    return model


# Train the model when this module is imported.
model = create_model()


# =====================================================
# 3. CLASSIFY CUSTOMER COMPLAINTS
# =====================================================

def classify_complaint(description):

    if not isinstance(description, str) or not description.strip():
        raise ValueError("A complaint description is required.")

    prediction = model.predict([description])[0]
    probabilities = model.predict_proba([description])[0]
    confidence = float(max(probabilities)) * 100

    return {
        "predicted_category": prediction,
        "confidence": round(confidence, 2)
    }


# =====================================================
# 4. EVALUATE MODEL PERFORMANCE
# =====================================================

def evaluate_model():

    descriptions = [item[0] for item in training_data]
    categories = [item[1] for item in training_data]

    validation = StratifiedKFold(
        n_splits=5,
        shuffle=True,
        random_state=42
    )

    scores = cross_validate(
        create_model(),
        descriptions,
        categories,
        cv=validation,
        scoring=[
            "accuracy",
            "precision_weighted",
            "recall_weighted",
            "f1_weighted"
        ]
    )

    return {
        "accuracy": round(scores["test_accuracy"].mean() * 100, 2),
        "precision": round(scores["test_precision_weighted"].mean() * 100, 2),
        "recall": round(scores["test_recall_weighted"].mean() * 100, 2),
        "f1_score": round(scores["test_f1_weighted"].mean() * 100, 2)
    }


# =====================================================
# 5. GENERATE AI CONFUSION MATRIX
# =====================================================

def evaluate_confusion_matrix():

    descriptions = [item[0] for item in training_data]
    categories = [item[1] for item in training_data]

    labels = sorted(set(categories))

    validation = StratifiedKFold(
        n_splits=5,
        shuffle=True,
        random_state=42
    )

    # Generate predictions for samples not used to train
    # the corresponding cross-validation fold.
    predictions = cross_val_predict(
        create_model(),
        descriptions,
        categories,
        cv=validation
    )

    matrix = confusion_matrix(
        categories,
        predictions,
        labels=labels
    )

    return {
        "labels": labels,
        "matrix": matrix.tolist(),
        "total_samples": len(descriptions)
    }


# =====================================================
# 6. EVALUATE PERFORMANCE BY CATEGORY
# =====================================================

def evaluate_category_performance():

    descriptions = [item[0] for item in training_data]
    categories = [item[1] for item in training_data]

    labels = sorted(set(categories))

    validation = StratifiedKFold(
        n_splits=5,
        shuffle=True,
        random_state=42
    )

    predictions = cross_val_predict(
        create_model(),
        descriptions,
        categories,
        cv=validation
    )

    report = classification_report(
        categories,
        predictions,
        labels=labels,
        output_dict=True,
        zero_division=0
    )

    category_results = []

    for label in labels:
        category_results.append({
            "category": label,
            "precision": round(report[label]["precision"] * 100, 2),
            "recall": round(report[label]["recall"] * 100, 2),
            "f1_score": round(report[label]["f1-score"] * 100, 2),
            "support": int(report[label]["support"])
        })

    return category_results


# =====================================================
# 8. INDEPENDENT TEST EVALUATION
# =====================================================

def evaluate_independent_test():

    descriptions = [item[0] for item in test_data]
    actual_categories = [item[1] for item in test_data]

    predictions = model.predict(descriptions)

    print("\n========== INDEPENDENT TEST RESULTS ==========\n")

    print(classification_report(
        actual_categories,
        predictions,
        zero_division=0
    ))

    print("Independent test confusion matrix:")

    labels = sorted(set(actual_categories))

    matrix = confusion_matrix(
        actual_categories,
        predictions,
        labels=labels
    )

    print("Categories:", labels)

    for row in matrix:
        print(row)

    correct = sum(
        actual == predicted
        for actual, predicted in zip(actual_categories, predictions)
    )

    accuracy = (correct / len(actual_categories)) * 100

    print(f"\nIndependent Test Accuracy: {accuracy:.2f}%")

# =====================================================
# 7. TEST THE AI MODEL
# =====================================================

if __name__ == "__main__":

    test_complaints = [
        "My mobile internet is very slow and videos keep buffering",
        "There is no signal in my area",
        "My internet keeps disconnecting",
        "I cannot make outgoing calls",
        "My phone has only one signal bar"
    ]

    print("\n========== ETHIONET MONITOR AI TEST ==========\n")

    for complaint in test_complaints:

        result = classify_complaint(complaint)

        print("Complaint:", complaint)
        print("Prediction:", result["predicted_category"])
        print("Confidence:", result["confidence"], "%")
        print("---------------------------------------------")

    print("\n========== MODEL EVALUATION ==========\n")

    metrics = evaluate_model()

    for metric, value in metrics.items():
        print(f"{metric.capitalize()}: {value}%")

    print("\n========== CONFUSION MATRIX ==========\n")

    result = evaluate_confusion_matrix()

    print("Categories:", result["labels"])
    print("Matrix:")

    for row in result["matrix"]:
        print(row)
    print("\n========== CATEGORY PERFORMANCE ==========\n")

    category_results = evaluate_category_performance()

    for item in category_results:
        print(item)
    evaluate_independent_test()
        
