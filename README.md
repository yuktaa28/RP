# RetinaPulse

RetinaPulse is a CMR Hackfest 4.0 prototype for offline diabetic retinopathy (DR) screening at rural healthcare camps. The goal is for a health worker to check a retinal image, run a model, and generate a report on an Android phone without internet access.

**Status** — Repository scaffold only. The diagram and roadmap describe planned work. No screening features or trained models are included.

> Screening aid only. Not a diagnosis. Consult an ophthalmologist.

## Repository layout

| Directory | Purpose |
| --- | --- |
| [mobile/](mobile/) | Flutter Android app for health workers |
| [ml/](ml/) | Python notebooks, TensorFlow training, and TensorFlow Lite export |
| [backend/](backend/) | FastAPI service for optional sync with PostgreSQL |
| [dashboard/](dashboard/) | React doctor dashboard built with Vite |
| [docs/](docs/architecture.md) | Architecture notes and offline requirements |

## Planned architecture

```mermaid
flowchart TD
    train["Python and TensorFlow training"] --> model["TensorFlow Lite export"]
    model -->|Bundled at build time| infer
    subgraph phone["Android phone · offline"]
        app["Flutter image capture"] --> quality{"Image usable?"}
        quality -->|Retake| app
        quality -->|Yes| infer["On-device inference"]
        infer --> result["Result and PDF report"]
        result --> store[("Encrypted local storage")]
    end
    store -.->|Optional sync| api["FastAPI"]
    api <--> db[("PostgreSQL")]
    dashboard["React and Vite doctor dashboard"] <--> api
```

## Six-phase roadmap

| Phase | Milestone | What to verify |
| --- | --- | --- |
| 1 | Mobile UI | Walk through both eyes using synthetic records and public sample images. |
| 2 | Image quality check | Prompt for a retake when an image is too blurry or poorly lit to grade. |
| 3 | AI model | Train a five-grade classifier, evaluate on held-out data, and export to TensorFlow Lite. |
| 4 | Offline integration | Run the bundled model and save encrypted results in airplane mode. |
| 5 | Reports | Generate a PDF offline and verify the exact disclaimer on every result screen and PDF. |
| 6 | Doctor dashboard sync | Sync demo records when online and review them in the dashboard. Verify that failed sync leaves offline work intact. |

## Optional local PostgreSQL

Docker Compose runs PostgreSQL alone. The mobile workflow requires no database server.
For backend development, set `POSTGRES_PASSWORD` in your shell or an ignored root `.env` file before first startup. From the repository root, run

```sh
docker compose config --quiet
docker compose up -d --wait postgres
docker compose exec postgres psql -U retinapulse -d retinapulse -c 'SELECT 1;'
```

The database listens on `127.0.0.1:5432`. Run `docker compose down` to stop it and retain the named volume. Use synthetic records only.

Read [AGENTS.md](AGENTS.md) before contributing.
