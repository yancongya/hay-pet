const hasExplicitHayPetApiBaseUrl = bool.hasEnvironment('HAYPET_API_BASE_URL');

const hayPetApiBaseUrl = String.fromEnvironment(
  'HAYPET_API_BASE_URL',
  defaultValue: 'http://localhost:8080/api/v1',
);
