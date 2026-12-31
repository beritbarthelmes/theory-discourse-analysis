"""
Project: Theory Discourse Analysis

Remove TEI XML files without abstracts before relevance
screening and stance classification.

Input: Directory containing TEI XML files.
Output: XML files retained for subsequent processing.
"""


import xml.etree.ElementTree as ET
import os

# assign directory
import argparse
parser = argparse.ArgumentParser()
parser.add_argument("-i", "--input_dir", required=True, help="Directory containing TEI XML files")
args = parser.parse_args()
articles_directory = args.input_dir

no_abstract_files = []
files = os.listdir(articles_directory)

# iterate over files in that directory
for filename in files:
  if filename.endswith(".xml"):
    # print(directory, filename)
    file = os.path.join(articles_directory, filename)
    # checking if it is a file
    tree = ET.parse(file)
    root = tree.getroot()
    abstract = root.find(".//{http://www.tei-c.org/ns/1.0}abstract")

    if abstract is None or abstract.text is None:
      no_abstract_files.append(filename)

for file in no_abstract_files:
    os.remove(os.path.join(articles_directory, file))
