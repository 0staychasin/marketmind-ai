"""Explainable content-based product recommendations (not a trained ML model)."""


def recommend_products(customer, products, limit=3):
    interests = {word.strip().lower() for word in customer["interests"].split(",") if word.strip()}
    ranked = []
    for product in products:
        tags = {word.strip().lower() for word in product["tags"].split(",") if word.strip()}
        matches = interests.intersection(tags)
        score = (len(matches) / max(len(interests), 1)) * 0.85 + min(product["sales_count"], 100) / 1000
        ranked.append({
            "id": product["id"], "name": product["name"], "category": product["category"],
            "price": product["price"], "score": round(score, 3),
            "matched_interests": sorted(matches),
            "reason": "Përputhet me interesat: " + ", ".join(sorted(matches)) if matches else "Sugjerim popullor në katalog",
        })
    return sorted(ranked, key=lambda item: item["score"], reverse=True)[:limit]
