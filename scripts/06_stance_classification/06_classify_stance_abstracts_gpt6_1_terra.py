"""
Project: Theory Discourse Analysis

Abstract-level stance classification using GPT-6.1 Terra.

Input: CSV containing article abstracts.
Output: Article-level stance classifications and rationales.
"""

import argparse
import json
from datetime import datetime, timezone
from pathlib import Path

import pandas as pd
from openai import OpenAI


# Model settings

MODEL = "gpt-6.1-terra"
TEMPERATURE = 0.0
TOP_P = 1.0
REASONING_EFFORT = "none"
MAX_OUTPUT_TOKENS = 256

CATEGORIES = {
    "ambiguous",
    "against",
    "support",
    "tacit_acceptance"
}


# Classification prompt (Supplement S3)

QUERY = """Human rates will be given three paragraphs of scientific articles, and they will have to categorize each paragraph into four categories, depending on how they relate to the concept of memory decay. The concept of memory decay in psychology describe the theory that memories traces are stored with an initial strength value and that this strength decays passively over time unless it is reactivated. They will receive the following instructions: Instructions for human raters: You will read an article about human memory and you should classify each article depending on how it discusses the idea that the strength of memories decay passively over time. You can assign one of four categories to the text. Use the following questions in this order to assign the categories: Does the text disagree with the idea that memory decay exists or disagree with the idea that it is the major cause of forgetting? If so, respond 'against'. Only assign this category if the text explicitly rejects all forms of memory decay, rather than just some version of it. Does the article implicitly assume that the concept of memory decay is true and then builds on it? If so, respond 'tacit_acceptance'. Assign this category if the text doesn't explicitly mention or discuss evidence for or against the general idea. Does the article explicitly agree with or provide evidence for the idea that memory decays over time? If so, respond 'support'. Only assign this category if the text specifically discusses evidence for the idea, or explicitly agrees that the idea is true. Does the text explicitly mention memory decay as one of several possibilities without discussing evidence for or against or without assuming it's true? If so, respond 'ambiguous'. Only assign this category if 'tacit_acceptance' doesn't fit. Provide a clear category label ("ambiguous" or "support" or "against" or "tacit acceptance") on the first line for the paragraph below followed by your rationale in a new paragraph."""


# Parse classification

def parse_response(text):

    parts = text.strip().splitlines()

    if not parts:
        return "", "", "empty_response"

    label = parts[0].strip().lower().replace(" ", "_")
    rationale = "\n".join(parts[1:]).strip()

    if label not in CATEGORIES:
        return "", rationale, "invalid_label"

    return label, rationale, "classified"


# Main analysis

def main():

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "-i", "--input",
        required=True,
        help="Input CSV"
    )

    parser.add_argument(
        "-o", "--output",
        required=True,
        help="Output CSV"
    )

    parser.add_argument(
        "--model",
        default=MODEL
    )

    args = parser.parse_args()

    source = Path(args.input)
    output = Path(args.output)

    if output.suffix.lower() != ".csv":
        output = output.with_suffix(".csv")

    log_file = output.with_suffix(".run.json")

    if (
        source.resolve() == output.resolve()
        or output.exists()
        or log_file.exists()
    ):
        raise FileExistsError(
            "Use a new output filename."
        )

    # Load article data

    data = pd.read_csv(
        source,
        dtype=str,
        keep_default_na=False
    )

    identifier = "ID" if "ID" in data.columns else "filename"

    if not {identifier, "abstract"}.issubset(data.columns):
        raise ValueError(
            "Input requires ID or filename, and abstract."
        )

    if (
        data[identifier].str.strip().eq("").any()
        or data[identifier].duplicated().any()
    ):
        raise ValueError(
            "Article identifiers must be unique and nonempty."
        )

    if data["abstract"].str.strip().str.lower().isin(
        ["", "na", "n/a"]
    ).any():
        raise ValueError(
            "Input contains missing abstracts."
        )

    client = OpenAI()

    output.parent.mkdir(
        parents=True,
        exist_ok=True
    )

    # Save run information

    settings = {
        "timestamp_utc": datetime.now(timezone.utc).isoformat(),
        "model": args.model,
        "temperature": TEMPERATURE,
        "top_p": TOP_P,
        "reasoning_effort": REASONING_EFFORT,
        "max_output_tokens": MAX_OUTPUT_TOKENS,
        "n_articles": len(data),
        "prompt": QUERY,
        "implementation": "Based on manuscript and Supplement S3"
    }

    log_file.write_text(
        json.dumps(settings, indent=2),
        encoding="utf-8"
    )

    # Classify article abstracts

    results = []

    for _, row in data.iterrows():

        response = client.responses.create(
            model=args.model,
            instructions=QUERY,
            input=row["abstract"],
            temperature=TEMPERATURE,
            top_p=TOP_P,
            reasoning={
                "effort": REASONING_EFFORT
            },
            max_output_tokens=MAX_OUTPUT_TOKENS,
            store=False
        )

        label, rationale, status = parse_response(
            response.output_text or ""
        )

        if response.status != "completed":
            label = ""
            status = f"response_{response.status}"

        article = row.to_dict()

        article.update({
            "AI_rating": label,
            "AI_rationale": rationale,
            "AI_model": response.model,
            "AI_response_id": response.id,
            "AI_status": status
        })

        results.append(article)

        pd.DataFrame(results).to_csv(
            output,
            index=False
        )

        print(
            f"{len(results)}/{len(data)}: "
            f"{row[identifier]} ({status})"
        )

    print(f"Results saved to {output}")


if __name__ == "__main__":
    main()
