/// Kalkar Kompakt's backend: the Edge Function `kalkar-kompakt` in the
/// knx-monitor Supabase project (supabase/functions/kalkar-kompakt). It
/// forwards NINA and DWD with CORS and turns the council portal and the
/// Amtsblatt list into JSON. A build can point elsewhere with
/// `--dart-define=KALKAR_API_BASE_URL=…`.
const String kalkarApiBaseUrl = String.fromEnvironment(
  'KALKAR_API_BASE_URL',
  defaultValue:
      'https://erruhlqtrnuxgguvbein.supabase.co/functions/v1/kalkar-kompakt',
);

/// The address of [route] on the backend, e.g. `/council.json`.
Uri kalkarApi(String route) => Uri.parse('$kalkarApiBaseUrl$route');
