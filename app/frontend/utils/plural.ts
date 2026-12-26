// « 1 ligne », « 3 lignes », « 0 ligne » : en français, zéro est au singulier.
export const plural = (count: number, one: string, many = `${one}s`) => `${count} ${count > 1 ? many : one}`
