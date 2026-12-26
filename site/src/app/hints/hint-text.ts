// The words of an explained hint, the same as the app's lib/ui/hint_text.dart and app_en.arb.
// test/hint_text_fixture_test.dart renders those into the fixture that the spec here checks.
import { Injectable } from '@angular/core';
import { Hint } from '../engine';

export interface HintWords {
  title: string;
  body: string;
}

type Unit = 'row' | 'column' | 'box' | 'region';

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
  single: () => $localize`:@@hint.technique.single:Only cell left`,
  confinement: () => $localize`:@@hint.technique.confinement:Confinement`,
  group: () => $localize`:@@hint.technique.group:Pairs and triples`,
};

/** The labels of the Sudoku, Takuzu and Crowns solvers (lib/core). */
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
  single: TECHNIQUES.single,
  confinement: TECHNIQUES.confinement,
  group: TECHNIQUES.group,
  solution: SOLUTION,
  hint: HINT,
};

function place(row: number, column: number): string {
  return $localize`:@@hint.place:row ${row + 1}:row:, column ${column + 1}:column:`;
}

function placeOf(cell: number, size: number): string {
  return place(Math.floor(cell / size), cell % size);
}

const harder = () => $localize`:@@hint.harder.title:Harder step`;
const mistake = () => $localize`:@@hint.mistake.title:Mistake`;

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
    if (technique.startsWith('mines.')) return mines(hint);
    if (technique.startsWith('bridges.')) return bridges(hint);
    const size = (args['size'] as number | undefined) ?? 1;
    const place = placeOf(hint.cell, size);
    // A conflict's technique names no puzzle; its args do.
    const puzzle = (args['puzzle'] as string | undefined) ?? technique.split('.')[0];
    const symbol = puzzle === 'takuzu' ? `${hint.value - 1}` : `${hint.value}`;
    switch (technique) {
      case 'conflict':
        return {
          title: mistake(),
          body:
            puzzle === 'crowns'
              ? crownConflict(args['clash'], place)
              : conflict(args['clash'], symbol, place),
        };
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
          title: harder(),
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
      case 'crowns.beyond':
        return {
          title: harder(),
          body: $localize`:@@hint.harder.crown:The next step needs a pattern that this hint does not explain. The solution has a crown in ${place}:place:.`,
        };
      case 'crowns.single': {
        const unit = args['unit'] as Unit;
        const name = unitName(unit, args['index'] as number);
        return { title: TECHNIQUES.single(), body: crownsSingle(unit, name, place) };
      }
      case 'crowns.confinement': {
        const unit = args['unit'] as Unit;
        const name = unitName(unit, args['index'] as number);
        return { title: TECHNIQUES.confinement(), body: confinement(unit, name, place) };
      }
      case 'crowns.group': {
        const units = unitList(args['unit'] as Unit, `${args['indices']}`);
        const others = unitList(args['other'] as Unit, `${args['otherIndices']}`);
        return {
          title: TECHNIQUES.group(),
          body: $localize`:@@hint.group.body:The crowns of ${units}:units: can only go in the strongly highlighted cells, which lie in ${others}:others:, one crown in each. So no other open cell of those (lightly highlighted) holds a crown, and this step rules it out there. This pattern only rules cells out. The selected cell, ${place}:place:, is where the solver's chain of steps ends up: Fill it in places a crown there.`,
        };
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

function crownConflict(clash: unknown, place: string): string {
  if (clash === true) {
    return $localize`:@@hint.conflict.crown.clash:The crown in ${place}:place: breaks a rule together with the highlighted cells. Erase it or change it before you go on.`;
  }
  if (clash === false) {
    return $localize`:@@hint.conflict.crown.noClash:The crown in ${place}:place: breaks no rule yet, but it does not fit the solution of this puzzle. Erase it or change it before you go on.`;
  }
  return $localize`:@@hint.conflict.crown.unknown:The crown in ${place}:place: does not fit the solution of this puzzle. Erase it or change it before you go on.`;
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

/** The number of a row or column, or the letter of a region. */
function unitName(unit: Unit, index: number): string {
  return unit === 'region' ? String.fromCharCode(65 + index) : `${index + 1}`;
}

/** Two or three units of one kind; `indices` is "0,2". */
function unitList(unit: Unit, indices: string): string {
  const [a, b, c] = indices.split(',').map((i) => unitName(unit, Number(i)));
  switch (unit) {
    case 'row':
      return c === undefined
        ? $localize`:@@hint.units.rows2:row ${a}:first:, row ${b}:second:`
        : $localize`:@@hint.units.rows3:row ${a}:first:, row ${b}:second:, row ${c}:third:`;
    case 'column':
      return c === undefined
        ? $localize`:@@hint.units.columns2:column ${a}:first:, column ${b}:second:`
        : $localize`:@@hint.units.columns3:column ${a}:first:, column ${b}:second:, column ${c}:third:`;
    default:
      return c === undefined
        ? $localize`:@@hint.units.regions2:region ${a}:first:, region ${b}:second:`
        : $localize`:@@hint.units.regions3:region ${a}:first:, region ${b}:second:, region ${c}:third:`;
  }
}

function crownsSingle(unit: Unit, name: string, place: string): string {
  switch (unit) {
    case 'row':
      return $localize`:@@hint.single.row:Every other cell of row ${name}:name: is ruled out by a crown (strongly highlighted) that shares its row, column or region, or touches it. So the crown of row ${name}:name: goes in ${place}:place:.`;
    case 'column':
      return $localize`:@@hint.single.column:Every other cell of column ${name}:name: is ruled out by a crown (strongly highlighted) that shares its row, column or region, or touches it. So the crown of column ${name}:name: goes in ${place}:place:.`;
    default:
      return $localize`:@@hint.single.region:Every other cell of region ${name}:name: is ruled out by a crown (strongly highlighted) that shares its row, column or region, or touches it. So the crown of region ${name}:name: goes in ${place}:place:.`;
  }
}

function confinement(unit: Unit, name: string, place: string): string {
  const end = $localize`:@@hint.confinement.end:So no crown goes in those cells. This pattern only rules cells out. The selected cell, ${place}:place:, is where the solver's chain of steps ends up: Fill it in places a crown there.`;
  switch (unit) {
    case 'row':
      return $localize`:@@hint.confinement.row:A crown of row ${name}:name: has to go in one of the strongly highlighted cells, its only open ones, and every one of them shares a row, column or region with, or touches, each cell outside row ${name}:name: that loses its crown option (lightly highlighted). ${end}:end:`;
    case 'column':
      return $localize`:@@hint.confinement.column:A crown of column ${name}:name: has to go in one of the strongly highlighted cells, its only open ones, and every one of them shares a row, column or region with, or touches, each cell outside column ${name}:name: that loses its crown option (lightly highlighted). ${end}:end:`;
    default:
      return $localize`:@@hint.confinement.region:A crown of region ${name}:name: has to go in one of the strongly highlighted cells, its only open ones, and every one of them shares a row, column or region with, or touches, each cell outside region ${name}:name: that loses its crown option (lightly highlighted). ${end}:end:`;
  }
}

function mines({ technique, args, cell, value }: Hint): HintWords {
  const size = args['size'] as number;
  const place = placeOf(cell, size);
  const number = args['number'] as number | undefined;
  switch (technique) {
    case 'mines.flag': {
      const remove = $localize`:@@hint.mines.flag.remove:Remove the flag before you go on.`;
      return {
        title: mistake(),
        body:
          number === undefined
            ? $localize`:@@hint.mines.flag.body:There is no mine under the flag in ${place}:place:. ${remove}:remove:`
            : $localize`:@@hint.mines.flag.number:There is no mine under the flag in ${place}:place:. The highlighted ${number}:number: next to it has too many flags and mines around it. ${remove}:remove:`,
      };
    }
    case 'mines.beyond':
      return {
        title: harder(),
        body: $localize`:@@hint.mines.beyond:The next step needs a pattern that this hint does not explain. In the solution, ${place}:place: has no mine.`,
      };
    case 'mines.single': {
      const at = placeOf(args['at'] as number, size);
      const found = args['found'] as number;
      const covered = args['covered'] as number;
      return {
        title: $localize`:@@hint.mines.single.title:One number`,
        body:
          value === 0
            ? minesSafe(number!, at, found, place)
            : minesMine(number!, at, found, covered, place),
      };
    }
    default:
      return { title: minesTitle(technique!), body: minesTry(technique!, args, value, place) };
  }
}

function knownMines(found: number): string {
  return found === 1
    ? $localize`:@@hint.mines.known.one:1 known mine`
    : $localize`:@@hint.mines.known.other:${found}:found: known mines`;
}

function minesSafe(number: number, at: string, found: number, place: string): string {
  return $localize`:@@hint.mines.single.safe:The ${number}:number: in ${at}:at: already touches ${knownMines(found)}:found: (strongly highlighted), so no other cell around it has one. So ${place}:place: is safe.`;
}

function minesMine(
  number: number,
  at: string,
  found: number,
  covered: number,
  place: string,
): string {
  const end = $localize`:@@hint.mines.single.end:so each of those is a mine, including ${place}:place:.`;
  if (found === 0) {
    return covered === 1
      ? $localize`:@@hint.mines.single.mine.one:The ${number}:number: in ${at}:at: touches exactly 1 covered cell, ${end}:end:`
      : $localize`:@@hint.mines.single.mine.other:The ${number}:number: in ${at}:at: touches exactly ${covered}:covered: covered cells, ${end}:end:`;
  }
  return covered === 1
    ? $localize`:@@hint.mines.single.more.one:The ${number}:number: in ${at}:at: touches ${knownMines(found)}:found: (strongly highlighted) and exactly 1 other covered cell, ${end}:end:`
    : $localize`:@@hint.mines.single.more.other:The ${number}:number: in ${at}:at: touches ${knownMines(found)}:found: (strongly highlighted) and exactly ${covered}:covered: other covered cells, ${end}:end:`;
}

function minesTitle(technique: string): string {
  switch (technique) {
    case 'mines.pair':
      return $localize`:@@hint.mines.pair.title:Two numbers`;
    case 'mines.triple':
      return $localize`:@@hint.mines.triple.title:Three numbers`;
    case 'mines.total':
      return $localize`:@@hint.mines.total.title:Mines left`;
    default:
      return $localize`:@@hint.mines.chain.title:Numbers together`;
  }
}

function minesTry(technique: string, args: Hint['args'], value: number, place: string): string {
  const end =
    value === 1
      ? $localize`:@@hint.mines.try.mine:In every one of them, ${place}:place: is a mine.`
      : $localize`:@@hint.mines.try.safe:In every one of them, ${place}:place: is safe.`;
  if (technique !== 'mines.total') {
    return $localize`:@@hint.mines.try.body:Try every way of placing mines in cells that are not open, so that the strongly highlighted numbers are right and any strongly highlighted mines stay. ${end}:end:`;
  }
  const total = args['total'] as number;
  const mineCount =
    total === 1
      ? $localize`:@@hint.mines.count.one:1 mine`
      : $localize`:@@hint.mines.count.other:${total}:total: mines`;
  return $localize`:@@hint.mines.try.counted:Try every way of placing mines in cells that are not open, so that the board has ${mineCount}:total: in all, the strongly highlighted numbers are right and any strongly highlighted mines stay. ${end}:end:`;
}

function bridgeCount(count: number): string {
  return count === 1
    ? $localize`:@@hint.bridges.one:1 bridge`
    : $localize`:@@hint.bridges.other:${count}:count: bridges`;
}

/** Bridges hints are about a line between two islands, not a cell. */
function bridges({ technique, args, value }: Hint): HintWords {
  const at = (row: string, column: string) => place(args[row] as number, args[column] as number);
  const here = at('row', 'column');
  const there = at('toRow', 'toColumn');
  if (technique === 'bridges.conflict') {
    return { title: mistake(), body: bridgesConflict(args['over'] === true, value, here, there) };
  }
  const atLeast = bridgeCount(args['atLeast'] as number);
  switch (technique) {
    case 'bridges.beyond':
      return {
        title: harder(),
        body: $localize`:@@hint.bridges.beyond:The next step needs a pattern that this hint does not explain. The solution has ${atLeast}:count: on the line from ${here}:here: to ${there}:there:.`,
      };
    case 'bridges.cut':
      return {
        title: $localize`:@@hint.bridges.cut.title:Only link`,
        body: $localize`:@@hint.bridges.cut.body:All islands must be connected, and the line from ${here}:here: to ${there}:there: is the only one still open between the highlighted islands on one side and the rest. So it must have at least ${atLeast}:count:.`,
      };
  }
  const number = args['number'] as number;
  const need = args['need'] as number;
  const others = args['others'] as number;
  const rest =
    others === 0
      ? $localize`:@@hint.bridges.others.none:Its other lines can take none.`
      : $localize`:@@hint.bridges.others.some:Its other lines can take at most ${others}:others: more.`;
  const start = $localize`:@@hint.bridges.start:The ${number}:number: at ${here}:here: needs ${need}:need: more. ${rest}:others:`;
  const end = $localize`:@@hint.bridges.end:So the line to ${there}:there: must have at least ${atLeast}:count:.`;
  switch (technique) {
    case 'bridges.count':
      return {
        title: $localize`:@@hint.bridges.count.title:Island count`,
        body: $localize`:@@hint.bridges.count.body:${start}:start: A line holds two; a full island or a crossing bridge closes it. ${end}:end:`,
      };
    case 'bridges.capacity':
      return {
        title: $localize`:@@hint.bridges.capacity.title:Neighbour limits`,
        body: $localize`:@@hint.bridges.capacity.body:${start}:start: A line also takes no more than the island at its other end still needs, and two 1s are never joined, nor two 2s twice, as the pair would be cut off. ${end}:end:`,
      };
    default:
      return {
        title: $localize`:@@hint.bridges.group.title:Closed group`,
        body: $localize`:@@hint.bridges.group.body:${start}:start: A line also takes no bridges that would finish a group of islands cut off from the rest, counting the neighbours' numbers too. ${end}:end:`,
      };
  }
}

function bridgesConflict(over: boolean, count: number, here: string, there: string): string {
  const one = count === 1;
  const lead = one
    ? $localize`:@@hint.bridges.conflict.one:There is 1 bridge on the line from ${here}:here: to ${there}:there:, more than the solution has`
    : $localize`:@@hint.bridges.conflict.other:There are ${count}:count: bridges on the line from ${here}:here: to ${there}:there:, more than the solution has`;
  const full = over
    ? $localize`:@@hint.bridges.conflict.over:, and an island there has more bridges than its number`
    : '';
  const off = one
    ? $localize`:@@hint.bridges.conflict.takeOne:Take it off before you go on.`
    : $localize`:@@hint.bridges.conflict.takeSome:Take one or both off before you go on.`;
  return `${lead}${full}. ${off}`;
}
