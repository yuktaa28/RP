# RetinaPulse project rules

These rules apply to all future work across the monorepo.

1. Use only free and open-source software and services. No paid APIs or paid cloud services.
2. The mobile app must work 100% offline. It may use the network only for optional sync.
3. Use the same diabetic retinopathy (DR) grades everywhere (0 = No DR, 1 = Mild, 2 = Moderate, 3 = Severe, 4 = Proliferative).
4. RetinaPulse is a demo prototype and is not a medical device. Every result screen and PDF must display the following disclaimer verbatim.

   > Screening aid only. Not a diagnosis. Consult an ophthalmologist.

5. Never commit real patient data. Use only public sample images and synthetic records. Check notebook outputs and test fixtures before committing.
6. Use feature branches. Keep code small and readable, comment non-obvious decisions, and add basic tests for each change in behavior.
7. Encrypt all locally stored patient data, including images, records, cached results, and saved reports.
