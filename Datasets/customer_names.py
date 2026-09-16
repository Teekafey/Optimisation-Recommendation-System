import csv
from faker import Faker
import os

# Initialize Faker
fake = Faker()
unique_names = set()

print("Generating 50,000 100% unique names...")

while len(unique_names) < 50000:
    f_name = fake.first_name()
    l_name = fake.last_name()
    unique_names.add((f_name, l_name))

filename = "customer_names.csv"

print("Writing to CSV file...")
with open(filename, mode='w', newline='', encoding='utf-8') as file:
    writer = csv.writer(file)
    writer.writerow(["First Name", "Last Name"])
    writer.writerows(unique_names)

absolute_path = os.path.abspath(filename)
print(f"Success! 50,000 names saved to: {absolute_path}")
