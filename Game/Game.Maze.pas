unit Game.Maze;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Types;

type
  /// <summary>
  ///   Represents the traversability of an individual maze cell.
  /// </summary>
  TMazeCell = (mcWall, mcPassage);

  /// <summary>
  ///   Represents a procedurally generated maze, providing passage layout,
  ///   configurable loops, traversability checks and pathfinding.
  /// </summary>
  TMaze = class
  private
    fWidth:    integer;
    fHeight:   integer;
    fCells:    TArray<TMazeCell>;
    fEntrance: TPoint;
    fExitCell: TPoint;

    function GetCell(const aX, aY: integer): TMazeCell;

    procedure SetCell(const aX, aY: integer; const aValue: TMazeCell);
    procedure Carve(const aPosition: TPoint);
    procedure OpenLoops(const aCount: integer);
    procedure Generate(const aOpenLoops: integer);
  public
    property Width: integer read fWidth;
    property Height: integer read fHeight;
    property Entrance: TPoint read fEntrance;
    property ExitCell: TPoint read fExitCell;
    property Cells[const aX, aY: integer]: TMazeCell read GetCell; default;

    function InBounds(const aPosition: TPoint): boolean;
    function IsPassable(const aPosition: TPoint): boolean;
    function TryNextStep(const aFrom, aTo: TPoint; out aStep: TPoint): boolean;

    constructor Create(const aWidth, aHeight, aOpenLoops: integer);
  end;

implementation

uses
  Aptus.Core;

{----------------------------------------------------------------------------------------------------------------------}
constructor TMaze.Create(const aWidth, aHeight, aOpenLoops: integer);
begin
  inherited Create;

  if (aWidth < 5) or (aHeight < 5) or not Odd(aWidth) or not Odd(aHeight) then
    raise EArgumentException.Create('Maze dimensions must be odd and at least 5');

  fWidth  := aWidth;
  fHeight := aHeight;

  SetLength(fCells, fWidth * fHeight);

  Generate(aOpenLoops);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMaze.InBounds(const aPosition: TPoint): boolean;
begin
  Result :=
    (aPosition.X >= 0) and (aPosition.X < fWidth) and
    (aPosition.Y >= 0) and (aPosition.Y < fHeight);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMaze.GetCell(const aX, aY: integer): TMazeCell;
begin
  if not InBounds(Point(aX, aY)) then exit(mcWall);

  Result := fCells[aY * fWidth + aX];
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMaze.SetCell(const aX, aY: integer; const aValue: TMazeCell);
begin
  fCells[aY * fWidth + aX] := aValue;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMaze.IsPassable(const aPosition: TPoint): boolean;
begin
  Result := GetCell(aPosition.X, aPosition.Y) = mcPassage;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMaze.Generate(const aOpenLoops: integer);
begin
  for var i := 0 to High(fCells) do
    fCells[i] := mcWall;

  Carve(Point(1, 1));

  OpenLoops(aOpenLoops);

  fEntrance := Point(1, 0);
  fExitCell := Point(fWidth - 2, fHeight - 1);

  SetCell(fEntrance.X, fEntrance.Y, mcPassage);
  SetCell(fExitCell.X, fExitCell.Y, mcPassage);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMaze.Carve(const aPosition: TPoint);
const
  DX: array[0..3] of integer = (0, 2, 0, -2);
  DY: array[0..3] of integer = (-2, 0, 2, 0);
var
  directions: array[0..3] of integer;
begin
  SetCell(aPosition.X, aPosition.Y, mcPassage);

  for var i := 0 to 3 do
    directions[i] := i;

  // Randomise the traversal order
  for var i := 3 downto 1 do
  begin
    var j   := Random(i + 1);
    var tmp := directions[i];

    directions[i] := directions[j];
    directions[j] := tmp;
  end;

  for var direction in directions do
  begin
    var next := Point(aPosition.X + DX[direction], aPosition.Y + DY[direction]);

    // Preserve the outer walls
    if (next.X <= 0) or (next.X >= fWidth - 1) or (next.Y <= 0) or (next.Y >= fHeight - 1) then continue;

    if IsPassable(next) then continue;

    // Remove the intervening wall
    SetCell(aPosition.X + DX[direction] div 2, aPosition.Y + DY[direction] div 2, mcPassage);

    Carve(next);
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMaze.OpenLoops(const aCount: integer);
var
  scope: TScope;
begin
  var candidates := scope.Owns(TList<TPoint>.Create);

  for var y := 1 to fHeight - 2 do
  begin
    for var x := 1 to fWidth - 2 do
    begin
      if Odd(x) = Odd(y) then continue;
      if fCells[y * fWidth + x] <> mcWall then continue;

      candidates.Add(Point(x, y));
    end;
  end;

  var remaining := aCount;

  while (remaining > 0) and (candidates.Count > 0) do
  begin
    var index := Random(candidates.Count);
    var cell  := candidates[index];

    SetCell(cell.X, cell.Y, mcPassage);
    candidates.Delete(index);

    Dec(remaining);
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMaze.TryNextStep(const aFrom, aTo: TPoint; out aStep: TPoint): boolean;
const
  DX: array[0..3] of integer = (0, 1, 0, -1);
  DY: array[0..3] of integer = (-1, 0, 1, 0);
var
  scope: TScope;
begin
  Result := False;
  aStep := aFrom;

  if not IsPassable(aFrom) then exit;
  if not IsPassable(aTo) then exit;
  if aFrom = aTo then exit;

  var source := aFrom.Y * fWidth + aFrom.X;
  var target := aTo.Y * fWidth + aTo.X;

  var previous: TArray<integer>;
  SetLength(previous, fWidth * fHeight);

  for var i := 0 to High(previous) do
    previous[i] := -1;

  var queue := scope.Owns(TQueue<integer>.Create);

  previous[source] := source;
  queue.Enqueue(source);

  while queue.Count > 0 do
  begin
    var current := queue.Dequeue;

    if current = target then break;

    var x := current mod fWidth;
    var y := current div fWidth;

    for var i := 0 to 3 do
    begin
      var p := Point(x + DX[i], y + DY[i]);

      if not IsPassable(p) then continue;

      var index := p.Y * fWidth + p.X;

      if previous[index] <> -1 then continue;

      previous[index] := current;
      queue.Enqueue(index);
    end;
  end;

  if previous[target] = -1 then exit;

  var step := target;

  while previous[step] <> source do
    step := previous[step];

  aStep  := Point(step mod fWidth, step div fWidth);
  Result := true;
end;

end.
