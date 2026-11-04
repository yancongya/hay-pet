import pytest
from fastapi.testclient import TestClient

from src.main import app


@pytest.mark.parametrize(
    'kind,payload',
    [
        ('weights', {'weight': 44.5, 'unit': 'g'}),
        ('expenses', {'amount': 18.5, 'category': 'food'}),
        ('events', {'record_type': 'checkup', 'description': 'Attachment check'}),
    ],
)
def test_record_attachment_array_survives_crud_and_partial_edits(kind, payload):
    client = TestClient(app)
    registered = client.post('/api/v1/auth/register', json={
        'username': 'attachment_contract',
        'email': 'attachment_contract@example.com',
        'password': 'test123456',
    })
    assert registered.status_code in (200, 201)
    headers = {'Authorization': f"Bearer {registered.json()['access_token']}"}
    pet = client.post('/api/v1/pets', headers=headers,
                      json={'name': 'Attachment check', 'type': 'parrot'})
    assert pet.status_code == 200
    url = f"/api/v1/pets/{pet.json()['id']}/{kind}"
    images = ['/uploads/test/image.png', '/uploads/test/video.mp4']
    created = client.post(url, headers=headers, json={
        **payload, 'date': '2026-11-03T10:00', 'images': images,
    })
    assert created.status_code == 200
    assert created.json()['images'] == images
    record_url = f"{url}/{created.json()['id']}"

    def read_images(expected):
        detail = client.get(record_url, headers=headers)
        assert detail.status_code == 200
        assert detail.json()['images'] == expected
        listing = client.get(url, headers=headers)
        assert listing.status_code == 200
        assert listing.json()[0]['images'] == expected

    read_images(images)
    edited = client.put(record_url, headers=headers, json={'notes': 'Preserve media'})
    assert edited.status_code == 200
    assert edited.json()['images'] == images
    read_images(images)
    edited = client.put(record_url, headers=headers, json={'images': images[1:]})
    assert edited.status_code == 200
    read_images(images[1:])
    cleared = client.put(record_url, headers=headers, json={'images': []})
    assert cleared.status_code == 200
    read_images(None)
    assert client.delete(record_url, headers=headers).status_code == 200
    assert client.get(record_url, headers=headers).status_code == 404
    assert client.get(url, headers=headers).json() == []
