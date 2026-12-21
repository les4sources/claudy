// Les espaces insécables du français : jamais un « : » ou un « » » seul en
// début de ligne. Pour un texte écrit dans le code, montré tel quel.
export const frenchSpaces = (text: string) => text.replace(/« /g, '«\u00a0').replace(/ (?=[»:;?!%€])/g, '\u00a0')
