import math

import numpy as np
from sklearn.cluster import DBSCAN


EARTH_RADIUS_KM = 6371.0088


def detect_hotspots(reports, radius_km=2, min_samples=3):
    """
    Detect geographical clusters of network complaints.

    Args:
        reports: List of report dictionaries.
        radius_km: Maximum distance between neighboring reports.
        min_samples: Minimum reports required to form a cluster.

    Returns:
        Dictionary containing hotspots and summary information.
    """

    valid_reports = []

    for report in reports:
        latitude = report.get("latitude")
        longitude = report.get("longitude")

        if latitude is None or longitude is None:
            continue

        try:
            latitude = float(latitude)
            longitude = float(longitude)
        except (TypeError, ValueError):
            continue

        if not (
            math.isfinite(latitude)
            and math.isfinite(longitude)
            and -90 <= latitude <= 90
            and -180 <= longitude <= 180
        ):
            continue

        valid_reports.append({
            "id": report.get("id"),
            "latitude": latitude,
            "longitude": longitude,
            "issue_type": report.get("issue_type", "Unknown"),
            "ai_category": report.get("ai_category") or report.get(
                "issue_type", "Unknown"
            )
        })

    if len(valid_reports) < min_samples:
        return {
            "success": True,
            "total_reports": len(valid_reports),
            "hotspot_count": 0,
            "hotspots": [],
            "message": "Not enough GPS reports to form a hotspot."
        }

    coordinates = np.radians([
        [report["latitude"], report["longitude"]]
        for report in valid_reports
    ])

    epsilon = radius_km / EARTH_RADIUS_KM

    model = DBSCAN(
        eps=epsilon,
        min_samples=min_samples,
        metric="haversine",
        algorithm="ball_tree"
    )

    labels = model.fit_predict(coordinates)

    clusters = {}

    for index, label in enumerate(labels):

        # -1 means the report is not part of a cluster.
        if label == -1:
            continue

        if label not in clusters:
            clusters[label] = []

        clusters[label].append(valid_reports[index])

    hotspots = []

    for cluster_id, cluster_reports in clusters.items():

        center_latitude = sum(
            report["latitude"] for report in cluster_reports
        ) / len(cluster_reports)

        center_longitude = sum(
            report["longitude"] for report in cluster_reports
        ) / len(cluster_reports)

        categories = {}

        for report in cluster_reports:
            category = report["ai_category"]
            categories[category] = categories.get(category, 0) + 1

        hotspots.append({
            "cluster_id": int(cluster_id),
            "report_count": len(cluster_reports),
            "center": {
                "latitude": round(center_latitude, 7),
                "longitude": round(center_longitude, 7)
            },
            "report_ids": [
                report["id"] for report in cluster_reports
            ],
            "categories": categories
        })

    return {
        "success": True,
        "total_reports": len(valid_reports),
        "hotspot_count": len(hotspots),
        "hotspots": hotspots,
        "noise_count": int(sum(labels == -1)),
        "radius_km": radius_km,
        "min_samples": min_samples
    }
