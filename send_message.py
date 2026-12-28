import requests

webhook_url = "http://localhost:5678/webhook-test/3b66559c-6627-47aa-a44e-973a56b82cc9"

payload = {
    "name": "Rina",
    "email": "rina@mail.com",
    "message": "My order arrived damaged and I want a refund!"
}

response = requests.post(webhook_url, json=payload)
print(f"Status code: {response.status_code}")
print(response.json())

if response.status_code == 200:
    print("Message successfully sent to Webhook!")
