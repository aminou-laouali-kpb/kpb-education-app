// Les deux notes « Ebola » telles que la production les sert depuis le 25/12/2026
// (lecture publique de l'API le 26/12/2026). La première correction les avait
// écrites sans le Soudan du Sud ni l'Ouganda ; country-copy-fix.ts ne remplace
// qu'un champ qui porte encore ce texte, mot pour mot. Ne pas « corriger » ce
// fichier : il décrit l'ancien texte.
export const TEXTES_SERVIS_2026_12_26: Readonly<
  Record<string, Readonly<Record<string, string>>>
> = {
  can: {
    mvpNoteFr:
      "Tu résides en RD Congo ? À cause d'Ebola, le Canada n'approuve aucune demande pour le moment. La mesure est prévue jusqu'au 25 février 2027. Parle à un conseiller KPB avant de payer quoi que ce soit.",
    mvpNoteEn:
      'Living in DR Congo? Because of Ebola, Canada is not approving any applications for now. The measure is set to run until 25 February 2027. Talk to a KPB advisor before paying anything.',
  },
  are: {
    mvpNoteFr:
      "Nationalité de la RD Congo : depuis le 6 juin 2026, les Émirats ne délivrent plus de nouveau visa à cause d'Ebola. La mesure était encore en vigueur le 1er décembre 2026. Parle à un conseiller KPB avant de payer quoi que ce soit.",
    mvpNoteEn:
      'DR Congo nationals: since 6 June 2026 the UAE has stopped issuing new visas because of Ebola. The measure was still in force on 1 December 2026. Talk to a KPB advisor before paying anything.',
  },
};
