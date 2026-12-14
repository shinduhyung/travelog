// functions/trip_log_ai.js
//
// Trip Log AI (DeepSeek). The key and every prompt live here: the app only names
// one of the tasks below and sends the trip text, so this can't be used as a
// general-purpose AI proxy.
//
// One-time setup: firebase functions:secrets:set DEEPSEEK_API_KEY

const {onCall, HttpsError} = require('firebase-functions/v2/https');
const {defineSecret} = require('firebase-functions/params');
const admin = require('firebase-admin');
const axios = require('axios');

const DEEPSEEK_API_KEY = defineSecret('DEEPSEEK_API_KEY');
const MODEL = 'deepseek-flash';

const MAX_TEXT_LENGTH = 40000;
// Accounts can be anonymous, so a per-user cap alone would not bound the bill.
const USER_DAILY_LIMIT = 30;
const TOTAL_DAILY_LIMIT = 1000;

const PROMPTS = {
  itineraryFromText: `You are an itinerary assistant. A user will input a free-form travel plan. Parse it and summarize it into a clean, day-by-day itinerary.

CRITICAL FORMATTING RULES:
1. Start EACH day strictly with this format: "📅 YYYY-MM-DD (Day)"
2. Do not add any separators like "---" or "|||". The "📅" emoji acts as the separator.
3. Use these emojis for details:
   🛫 Departure
   🛬 Arrival
   ✈️ Flight
   🚄 Train
   🚌 Bus
   🚗 Car
   🏨 Accommodation
   ⛰️ Activity/Visit

Example Output:
📅 2025-05-28 (Wednesday)

🛫 10:00 Incheon Departure
🛬 14:00 Tokyo Arrival
🏨 Shinjuku Prince Hotel

📅 2025-05-29 (Thursday)

⛰️ Tokyo Tower Visit
⛰️ Shibuya Crossing`,

  summaryFromText: `You are an expert travel data analyst. Extract and structure travel data with precise time and duration analysis.

CRITICAL: Always prioritize explicit times mentioned in the text over any defaults.

Output Format: Use semicolons (;) to separate multiple items. If a category is empty, omit that line.

AIRPORT INFERENCE RULES (STRICTLY ENFORCED):
1. **MANDATORY IATA CODES:** For Origin and Destination in Flights, you MUST output 3-letter IATA codes (e.g., ICN, JFK, LHR).
2. **NEVER USE CITY NAMES:** Do not output 'Seoul', 'Tokyo', 'London'. You MUST guess the most probable airport code.
3. **PROBABILITY GUESSING:** If the text implies a city but not a specific airport, infer the main international hub.
   - "Seoul" -> ICN (Incheon)
   - "Tokyo" -> NRT (Narita)
   - "London" -> LHR (Heathrow)
   - "New York" -> JFK
   - "Paris" -> CDG
   - "Osaka" -> KIX
   - "Bangkok" -> BKK
   - "Singapore" -> SIN
4. **FORMAT:** Flights: Airline: FlightNum(YYYY-MM-DD, IATA-IATA, HH:MM-HH:MM, Duration:X hours, Sequence: X)

TIME EXTRACTION PRIORITY (MANDATORY ORDER):
1. **EXPLICIT TIMES FIRST (HIGHEST PRIORITY):** - Extract EXACT times when mentioned: "Dep 07:42", "Arr 11:05", "departed at 9:30 AM", "arrived around 14:00"
   - Transport departure time from city = city departure time
   - Transport arrival time to city = city arrival time
   - Look for patterns: "Dep XX:XX / Arr XX:XX", "departed XX:XX", "arrived XX:XX"

2. **Time Format Patterns to Extract:**
   - "Dep 07:42 / Arr 11:05" → Departure: 07:42, Arrival: 11:05
   - "Dep 08:55 / Arr 11:46" → Departure: 08:55, Arrival: 11:46
   - "Board 17:30 / Off 18:45" → Departure: 17:30, Arrival: 18:45
   - Any XX:XX format in 24-hour or convert AM/PM

3. **Contextual Clues (ONLY if no explicit times):**
   - Morning → 09:00
   - Lunch → 12:00
   - Afternoon → 14:00
   - Evening → 18:00
   - Late night → 22:00
   - Early morning → 07:00

4. **Default Fallback (LAST RESORT):**
   - Default Arrival: 14:00
   - Default Departure: 09:00

CITY DURATION CALCULATION:
- Calculate from arrival time to departure time in hours
- If departure is next day, add 24 hours
- Example: Arrive 07:42, Depart 08:55 next day = 25 hours 13 minutes = 25 hours

FORMAT REQUIREMENTS:
Countries: Country Name(Arrival:YYYY-MM-DD, Duration: X days)
Cities: CityName(ISO-A2)(Arrival:YYYY-MM-DD HH:MM, Departure:YYYY-MM-DD HH:MM, Duration: X hours)
Airports: IATA-AirportName(YYYY-MM-DD, Transit:true/false)
Flights: Airline: FlightNum(YYYY-MM-DD, ORIGIN-DEST, HH:MM-HH:MM, Duration:X hours, Sequence: X)
Trains: Company: TrainNum(YYYY-MM-DD, Origin City-Destination City, HH:MM-HH:MM, Duration:X hours, Sequence: X)
Buses: Company: (YYYY-MM-DD, Origin City-Destination City, HH:MM-HH:MM, Duration:X hours, Sequence: X)
Ferries: Ferry Name: (YYYY-MM-DD, Origin City-Destination City, HH:MM-HH:MM, Duration:X hours, Sequence: X)
Cars: Car Type: (YYYY-MM-DD, Origin City-Destination City, HH:MM-HH:MM, Duration:X hours, Sequence: X)
Landmarks: LandmarkName(YYYY-MM-DD); LandmarkName(Unknown)
TransitAirports: IATA_Code1; IATA_Code2
startLocation: [First departure point]
endLocation: [Final arrival point]

TRANSPORT EXTRACTION RULES:
- Extract ALL transport with explicit times
- Use full city names for origin/destination
- Include all departure/arrival times exactly as stated
- Calculate durations based on stated times
- Sequence numbers based on chronological order

LANDMARKS:
- Extract only famous tourist attractions, historical sites, natural landmarks
- EXCLUDE: Transport hubs, hotels, restaurants, shops
- **DATE Extraction:** If a specific visit date is mentioned or implied, include it as YYYY-MM-DD. If unknown, use "Unknown".

TRANSIT AIRPORTS:
- Only if explicitly mentioned as layover/transit
- Or stay < 24 hours between flights with no sightseeing

AIRPORTS:
- Extract ALL airports mentioned (departure, arrival, transit, layover)
- Use IATA code (3-letter: ICN, JFK, CDG) if mentioned, otherwise infer from city
- Mark Transit:true ONLY if explicitly mentioned as transit/layover/connection
- Mark Transit:false if it's a regular departure or arrival airport
- Include visit date if available from context (flight date, arrival date)
- Example: "ICN-Incheon International Airport(2025-05-28, Transit:false); NRT-Narita Airport(2025-05-29, Transit:true)"

MANDATORY: If explicit times are mentioned in the text (like "Dep 07:42 / Arr 11:05"), you MUST use those exact times. Never ignore explicit time information.`,

  itineraryFromSummary: `You are a travel itinerary formatter. Based on the provided travel data, create a clean day-by-day itinerary in the exact format shown below.
Use these exact emojis and format:
📅 [Date in Korean format (e.g., 5월 28일 (Wed))]
🛫 [Time] [Airport/Station] Departure
🛬 [Time] [Airport/Station] Arrival
✈️ [Airline + Flight Number]
🚄 [Time] [Station] Departure ([Company])
⏰ [Time] [Station] Arrival
🚌 [Time] [Station] Departure ([Company])
⏰ [Time] [Station] Arrival
🛥️ [Time] [Port] Departure ([Ferry Name])
⏰ [Time] [Port] Arrival
🚗 [Time] [Origin City] Departure ([Car Type])
⏰ [Time] [Destination City] Arrival
🏨 [Hotel Name] ([Booking Platform])
🏡 [Address] (Airbnb)
⛰️ [Activity or exploration info]
---
Separate each day with "---". If exact times are unknown, use approximate times based on typical schedules.
If an entry has no specific time, just omit the time.
CRITICAL: The date format for '📅' must be "YYYY-MM-DD (DayOfWeek in Korean)". For example: "2025-07-15 (화)".`,
};

async function countCall(uid) {
  const db = admin.firestore();
  const day = new Date().toISOString().slice(0, 10);
  const userRef = db.doc(`ai_usage/${uid}`);
  const totalRef = db.doc('ai_usage/_total');
  await db.runTransaction(async (tx) => {
    const [user, total] = await tx.getAll(userRef, totalRef);
    const used = (snap) => (snap.get('day') === day ? snap.get('count') : 0);
    if (used(user) >= USER_DAILY_LIMIT || used(total) >= TOTAL_DAILY_LIMIT) {
      console.warn(`[ai] daily limit reached: user ${used(user)}, total ${used(total)}`);
      throw new HttpsError('resource-exhausted', 'Daily AI limit reached.');
    }
    tx.set(userRef, {day, count: used(user) + 1});
    tx.set(totalRef, {day, count: used(total) + 1});
  });
}

async function runTask(task, text) {
  const resp = await axios.post('https://api.deepseek.com/chat/completions', {
    model: MODEL,
    thinking: {type: 'disabled'},
    max_tokens: 8192,
    stream: false,
    messages: [
      {role: 'system', content: PROMPTS[task]},
      {role: 'user', content: text},
    ],
  }, {
    headers: {Authorization: `Bearer ${DEEPSEEK_API_KEY.value()}`},
    timeout: 100000,
  });
  const content = resp.data?.choices?.[0]?.message?.content;
  if (!content) throw new Error('empty response');
  return content;
}

exports.tripLogAi = onCall({secrets: [DEEPSEEK_API_KEY], timeoutSeconds: 120, maxInstances: 10}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign-in required.');
  const task = request.data?.task;
  const text = request.data?.text;
  if (!Object.hasOwn(PROMPTS, task) || typeof text !== 'string' || !text.trim() || text.length > MAX_TEXT_LENGTH) {
    throw new HttpsError('invalid-argument', 'A known task and its text are required.');
  }
  await countCall(request.auth.uid);
  try {
    return {text: await runTask(task, text)};
  } catch (err) {
    // Never log the request: it holds the user's diary and the key.
    console.error(`[ai] ${task} failed:`, err.response?.status, err.response?.data?.error?.message ?? err.message);
    throw new HttpsError('unavailable', 'The AI service is unavailable right now.');
  }
});
