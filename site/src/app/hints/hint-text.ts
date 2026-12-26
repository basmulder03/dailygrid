// The words of an explained hint, the same as the app's lib/ui/hint_text.dart and app_en.arb.
// test/hint_text_fixture_test.dart renders those into the fixture that the spec here checks.
import { Injectable } from '@angular/core';
import { Hint } from '../engine';

export interface HintWords {
  title: string;
  body: string;
}

type Unit = 'row' | 'column' | 'box';

const SOLUTION = () => $localize`:@@hint.solution.title:Solution`;
const HINT = () => $localize`:@@hint.technique.other:Hint`;

const TECHNIQUES = {
  hiddenSingle: () => $localize`:@@hint.technique.hiddenSingle:Hidden single`,
  nakedSingle: () => $localize`:@@hint.technique.nakedSingle:Naked single`,
  pointing: () => $localize`:@@hint.technique.pointing:Pointing`,
  claiming: () => $localize`:@@hint.technique.claiming:Claiming`,
  nakedPair: () => $localize`:@@hint.technique.nakedPair:Naked pair`,
  hiddenPair: () => $localize`:@@hint.technique.hiddenPair:Hidden pair`,
  nakedTriple: () => $localize`:@@hint.technique.nakedTriple:Naked triple`,
  hiddenTriple: () => $localize`:@@hint.technique.hiddenTriple:Hidden triple`,
  xWing: () => $localize`:@@hint.technique.xWing:X-Wing`,
  xyWing: () => $localize`:@@hint.technique.xyWing:XY-Wing`,
  pairs: () => $localize`:@@hint.technique.pairs:Pairs`,
  sandwich: () => $localize`:@@hint.technique.sandwich:Sandwich`,
  balance: () => $localize`:@@hint.technique.balance:Count balance`,
  uniqueLines: () => $localize`:@@hint.technique.uniqueLines:Unique lines`,
  elimination: () => $localize`:@@hint.technique.elimination:Balance elimination`,
};

/** The English labels of the Sudoku and Takuzu solvers (lib/core). */
const LABELS: Record<string, () => string> = {
  'Hidden single': TECHNIQUES.hiddenSingle,
  'Naked single': TECHNIQUES.nakedSingle,
  Pointing: TECHNIQUES.pointing,
  Claiming: TECHNIQUES.claiming,
  'Naked pair': TECHNIQUES.nakedPair,
  'Hidden pair': TECHNIQUES.hiddenPair,
  'Naked triple': TECHNIQUES.nakedTriple,
  'Hidden triple': TECHNIQUES.hiddenTriple,
  'X-Wing': TECHNIQUES.xWing,
  'XY-Wing': TECHNIQUES.xyWing,
  Pairs: TECHNIQUES.pairs,
  Sandwich: TECHNIQUES.sandwich,
  'Count balance': TECHNIQUES.balance,
  'Unique lines': TECHNIQUES.uniqueLines,
  'Balance elimination': TECHNIQUES.elimination,
  solution: SOLUTION,
  hint: HINT,
};

function placeOf(cell: number, size: number): string {
  const row = Math.floor(cell / size) + 1;
  const column = (cell % size) + 1;
  return $localize`:@@hint.place:row ${row}:row:, column ${column}:column:`;
}

@Injectable({ providedIn: 'root' })
export class HintText {
  words(hint: Hint): HintWords {
    const { technique, args } = hint;
    // Lights Out presses come without a technique or args; its board is 5 by 5.
    if (technique === null) {
      const place = placeOf(hint.cell, 5);
      return {
        title: $localize`:@@hint.shortest.title:Shortest way`,
        body: $localize`:@@hint.shortest.body:The light in ${place}:place: is part of a shortest way to finish from this board. This hint added 2 moves.`,
      };
    }
    const size = (args['size'] as number | undefined) ?? 1;
    const place = placeOf(hint.cell, size);
    const symbol = technique.startsWith('takuzu.') ? `${hint.value - 1}` : `${hint.value}`;
    const mistake = $localize`:@@hint.mistake.title:Mistake`;
    switch (technique) {
      case 'conflict':
        return { title: mistake, body: conflict(args['clash'], symbol, place) };
      case 'sudoku.nakedSingle':
        return {
          title: TECHNIQUES.nakedSingle(),
          body: $localize`:@@hint.nakedSingle.body:The cell in ${place}:place: sees every digit except ${symbol}:symbol: in its row, column and box (the cells holding them are strongly highlighted), so it must be ${symbol}:symbol:.`,
        };
      case 'sudoku.hiddenSingle': {
        const unit = args['unit'] as Unit;
        const name = `${(args['index'] as number) + 1}`;
        const body = hint.evidence.length === 0 ? lastCell : hiddenSingle;
        return { title: TECHNIQUES.hiddenSingle(), body: body(unit, name, symbol, place) };
      }
      case 'sudoku.pointing':
      case 'sudoku.claiming':
      case 'sudoku.nakedPair':
      case 'sudoku.nakedTriple': {
        const step = technique.slice('sudoku.'.length) as Elimination;
        const digits = `${args['digits']}`;
        return {
          title: TECHNIQUES[step](),
          body: elimination(step, digits, hint.eliminated.length, place, symbol),
        };
      }
      case 'sudoku.beyond':
        return {
          title: $localize`:@@hint.harder.title:Harder step`,
          body: $localize`:@@hint.harder.body:The next step needs a pattern that this hint does not explain. The solution has a ${symbol}:symbol: in ${place}:place:.`,
        };
      case 'takuzu.pairs':
      case 'takuzu.sandwich':
      case 'takuzu.balance':
      case 'takuzu.uniqueLines':
      case 'takuzu.elimination': {
        const step = technique.slice('takuzu.'.length) as TakuzuStep;
        return { title: TECHNIQUES[step](), body: takuzu(step, hint, place, symbol) };
      }
      case 'solution':
        return {
          title: SOLUTION(),
          body: $localize`:@@hint.solution.body:Logic finds no further step here. In the solution, ${place}:place: holds ${symbol}:symbol:.`,
        };
      default: {
        const label = args['label'] as string | undefined;
        return {
          title: label === undefined ? HINT() : (LABELS[label]?.() ?? label),
          body: $localize`:@@hint.logic.body:The logic solver can fill ${place}:place:.`,
        };
      }
    }
  }
}

function conflict(clash: unknown, symbol: string, place: string): string {
  if (clash === true) {
    return $localize`:@@hint.conflict.clash:The ${symbol}:symbol: in ${place}:place: breaks a rule together with the highlighted cells. Erase it or change it before you go on.`;
  }
  if (clash === false) {
    return $localize`:@@hint.conflict.noClash:The ${symbol}:symbol: in ${place}:place: breaks no rule yet, but it does not fit the solution of this puzzle. Erase it or change it before you go on.`;
  }
  return $localize`:@@hint.conflict.unknown:The ${symbol}:symbol: in ${place}:place: does not fit the solution of this puzzle. Erase it or change it before you go on.`;
}

function lastCell(unit: Unit, name: string, symbol: string, place: string): string {
  switch (unit) {
    case 'row':
      return $localize`:@@hint.lastCell.row:The ${symbol}:symbol: of row ${name}:name: has to go in the one empty cell left, ${place}:place:.`;
    case 'column':
      return $localize`:@@hint.lastCell.column:The ${symbol}:symbol: of column ${name}:name: has to go in the one empty cell left, ${place}:place:.`;
    default:
      return $localize`:@@hint.lastCell.box:The ${symbol}:symbol: of box ${name}:name: has to go in the one empty cell left, ${place}:place:.`;
  }
}

function hiddenSingle(unit: Unit, name: string, symbol: string, place: string): string {
  switch (unit) {
    case 'row':
      return $localize`:@@hint.hiddenSingle.row:In row ${name}:name:, the ${symbol}:symbol: can only go in ${place}:place:: every other empty cell there already sees a ${symbol}:symbol: (strongly highlighted).`;
    case 'column':
      return $localize`:@@hint.hiddenSingle.column:In column ${name}:name:, the ${symbol}:symbol: can only go in ${place}:place:: every other empty cell there already sees a ${symbol}:symbol: (strongly highlighted).`;
    default:
      return $localize`:@@hint.hiddenSingle.box:In box ${name}:name:, the ${symbol}:symbol: can only go in ${place}:place:: every other empty cell there already sees a ${symbol}:symbol: (strongly highlighted).`;
  }
}

type Elimination = 'pointing' | 'claiming' | 'nakedPair' | 'nakedTriple';

function elimination(
  step: Elimination,
  digits: string,
  count: number,
  place: string,
  symbol: string,
): string {
  const cells =
    count === 1
      ? $localize`:@@hint.cells.one:1 cell`
      : $localize`:@@hint.cells.other:${count}:count: cells`;
  const end = $localize`:@@hint.elimination.end:This pattern only rules options out. The selected cell, ${place}:place:, is where the solver's chain of steps ends up: Fill it in places ${symbol}:symbol: there.`;
  switch (step) {
    case 'pointing':
      return $localize`:@@hint.pointing.body:In the lightly highlighted box the ${digits}:digits: can only go in the strongly highlighted cells, which share one line, so no other cell of that line can hold it. So this step removes it as an option from ${cells}:cells: (lightly highlighted). ${end}:end:`;
    case 'claiming':
      return $localize`:@@hint.claiming.body:In the lightly highlighted line the ${digits}:digits: can only go in the strongly highlighted cells, which share one box, so no other cell of that box can hold it. So this step removes it as an option from ${cells}:cells: (lightly highlighted). ${end}:end:`;
    case 'nakedPair':
      return $localize`:@@hint.nakedPair.body:The strongly highlighted cells can only hold two digits between them (${digits}:digits:), so no other cell of the lightly highlighted group can hold either of them. So this step removes them as options from ${cells}:cells: (lightly highlighted). ${end}:end:`;
    case 'nakedTriple':
      return $localize`:@@hint.nakedTriple.body:The strongly highlighted cells can only hold three digits between them (${digits}:digits:), so no other cell of the lightly highlighted group can hold any of them. So this step removes them as options from ${cells}:cells: (lightly highlighted). ${end}:end:`;
  }
}

type TakuzuStep = 'pairs' | 'sandwich' | 'balance' | 'uniqueLines' | 'elimination';

function takuzu(step: TakuzuStep, hint: Hint, place: string, symbol: string): string {
  const row = hint.args['unit'] === 'row';
  const name = `${(hint.args['index'] as number) + 1}`;
  const other = `${1 - (hint.value - 1)}`;
  switch (step) {
    case 'pairs':
      return row
        ? $localize`:@@hint.pairs.row:row ${name}:name: has two ${other}:other: next to each other (strongly highlighted), and three equal symbols may not be in a row. So ${place}:place: must be ${symbol}:symbol:.`
        : $localize`:@@hint.pairs.column:column ${name}:name: has two ${other}:other: next to each other (strongly highlighted), and three equal symbols may not be in a row. So ${place}:place: must be ${symbol}:symbol:.`;
    case 'sandwich':
      return row
        ? $localize`:@@hint.sandwich.row:row ${name}:name: has a ${other}:other: on each side of ${place}:place: (strongly highlighted), and three equal symbols may not be in a row. So ${place}:place: must be ${symbol}:symbol:.`
        : $localize`:@@hint.sandwich.column:column ${name}:name: has a ${other}:other: on each side of ${place}:place: (strongly highlighted), and three equal symbols may not be in a row. So ${place}:place: must be ${symbol}:symbol:.`;
    case 'balance': {
      const half = Math.floor((hint.args['size'] as number) / 2);
      return row
        ? $localize`:@@hint.balance.row:row ${name}:name: already has all its ${half}:half: ${other}:other: (strongly highlighted), and each symbol must appear ${half}:half: times. So every empty cell left in it, including ${place}:place:, is ${symbol}:symbol:.`
        : $localize`:@@hint.balance.column:column ${name}:name: already has all its ${half}:half: ${other}:other: (strongly highlighted), and each symbol must appear ${half}:half: times. So every empty cell left in it, including ${place}:place:, is ${symbol}:symbol:.`;
    }
    case 'uniqueLines': {
      const twin = (hint.args['twin'] as number) + 1;
      return row
        ? $localize`:@@hint.uniqueLines.row:row ${name}:name: has two empty cells left, which must hold one 0 and one 1. Filling ${place}:place: the other way round would make row ${name}:name: identical to row ${twin}:twin: (strongly highlighted), and no two rows may be the same. So ${place}:place: must be ${symbol}:symbol:.`
        : $localize`:@@hint.uniqueLines.column:column ${name}:name: has two empty cells left, which must hold one 0 and one 1. Filling ${place}:place: the other way round would make column ${name}:name: identical to column ${twin}:twin: (strongly highlighted), and no two columns may be the same. So ${place}:place: must be ${symbol}:symbol:.`;
    }
    case 'elimination':
      return row
        ? $localize`:@@hint.balanceElimination.row:If ${place}:place: were ${other}:other:, row ${name}:name: would have all its ${other}:other:, so every empty cell left would have to be ${symbol}:symbol:, and row ${name}:name: would then have three equal symbols in a row. That is not allowed, so ${place}:place: must be ${symbol}:symbol:.`
        : $localize`:@@hint.balanceElimination.column:If ${place}:place: were ${other}:other:, column ${name}:name: would have all its ${other}:other:, so every empty cell left would have to be ${symbol}:symbol:, and column ${name}:name: would then have three equal symbols in a row. That is not allowed, so ${place}:place: must be ${symbol}:symbol:.`;
  }
}
