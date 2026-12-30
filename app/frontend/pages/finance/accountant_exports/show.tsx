// L'EXPORT POUR LE COMPTABLE : un exercice d'une structure, en un ZIP de CSV.
// Rendu par `Finance::AccountantExportsController#show`.
import { Head } from "@inertiajs/react";
import { useState } from "react";

import {
  PageGuide,
  type GuideProps,
} from "../../../components/finance/PageGuide";
import {
  Button,
  Card,
  Code,
  Empty,
  Facts,
  PageHeader,
  SearchableSelect,
  type SelectOption,
} from "../../../components/ui";

export type Props = {
  guide: GuideProps;
  years: SelectOption[];
  yearId: string;
  downloadUrl: string;
};

const FILES = [
  [
    "journaux.csv",
    "Toutes les écritures de l’exercice, ligne par ligne, par journal et numéro de pièce, avec le tiers, le pôle et l’origine.",
  ],
  [
    "grand-livre.csv",
    "Chaque compte : solde d’ouverture, mouvements et solde qui court.",
  ],
  [
    "balance.csv",
    "Ouverture, débit, crédit et solde de clôture de chaque compte.",
  ],
  [
    "balance-tiers.csv",
    "Les soldes de fin d’exercice, tiers par tiers : fournisseurs, clients, prêteurs.",
  ],
  [
    "comptes-annuels.csv",
    "Bilan, compte de résultats et affectation au schéma abrégé de la BNB, avec l’exercice précédent.",
  ],
  [
    "immobilisations.csv",
    "Le registre des immobilisations et leurs amortissements.",
  ],
];

export default function Show({ guide, years, yearId, downloadUrl }: Props) {
  const [year, setYear] = useState(yearId);
  return (
    <>
      <Head title="Export pour le comptable" />
      <PageHeader
        dense
        title="Export pour le comptable"
        phrase="Un exercice entier, en un seul fichier à envoyer."
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {years.length === 0 ? (
          <Empty title="Aucun exercice">
            {guide
              ? "Crée-le d’abord dans Exercices."
              : "Aucun exercice n’est encore ouvert dans Claudy pour cette structure."}
          </Empty>
        ) : (
          <div className="ui-bk-filters is-compact">
            <SearchableSelect
              label="Exercice"
              options={years}
              value={year}
              onChange={setYear}
            />
            <Button
              variant="primary"
              icon="download"
              href={`${downloadUrl}?fiscal_year_id=${year}`}
            >
              Télécharger le ZIP
            </Button>
          </div>
        )}
        <Card
          title="Ce que contient le ZIP"
          sub="Format belge : point-virgule, virgule décimale, UTF-8. Excel l’ouvre d’un double clic."
        >
          <Facts
            items={FILES.map(([name, text]) => ({ label: name, value: text }))}
          />
          <p className="ui-hint">
            Un exercice encore ouvert donne des chiffres provisoires : le
            fichier <Code>LISEZMOI</Code> le rappelle.
          </p>
        </Card>
      </div>
    </>
  );
}
