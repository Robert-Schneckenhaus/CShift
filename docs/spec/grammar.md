# Grammar

The complete syntax of CShift in the [notation](README.md#notation) of this reference. The rules are collected from
the chapters, which also give their meaning; the expression rules spell out the [precedence table](expressions.md#precedence).
The grammar describes the syntax only: whether a program is valid also depends on the rules of the chapters (types,
names, the bodies that are not allowed after `if`, ...).

## Lexical grammar

See [lexical structure](lexical.md) for comments, white space, the keywords and the contextual words.

```ebnf
Identifier = IdentStart { IdentStart | Digit } ;
IdentStart = 'A'..'Z' | 'a'..'z' | '_' | any byte of a non-ASCII UTF-8 character ;
Digit      = '0'..'9' ;
HexDigit   = Digit | 'a'..'f' | 'A'..'F' ;

IntegerLiteral = ( DecimalDigits | '0x' HexDigits | '0X' HexDigits | '0b' BinDigits | '0B' BinDigits ) [ IntSuffix ] ;
DecimalDigits  = Digit { Digit | '_' } ;
HexDigits      = HexDigit { HexDigit | '_' } ;
BinDigits      = ( '0' | '1' ) { '0' | '1' | '_' } ;
IntSuffix      = any combination of 'u', 'U', 'l', 'L' ;

FloatLiteral = DecimalDigits [ '.' DecimalDigits ] [ Exponent ] [ FloatSuffix ] ;   (* with '.', an exponent or a suffix *)
Exponent     = ( 'e' | 'E' ) [ '+' | '-' ] Digit { Digit } ;
FloatSuffix  = 'f' | 'F' | 'd' | 'D' ;

CharLiteral   = "'" ( any character but "'", '\' and a line break | Escape ) "'" ;
StringLiteral = '"' { any character but '"', '\' and a line break | Escape } '"' ;
Escape        = '\' ( 'n' | 't' | 'r' | '0' | 'a' | 'b' | 'f' | 'v' | '\' | "'" | '"' )
              | '\x' HexDigit HexDigit
              | '\u' HexDigit HexDigit HexDigit HexDigit ;

InterpolatedString = '$"' { Text | '{{' | '}}' | Hole } '"' ;
Hole               = '{' Expression [ ',' Alignment ] [ ':' Format ] '}' ;
Alignment          = [ '-' ] DecimalDigits ;
Format             = a letter and up to two digits ;

Literal = IntegerLiteral | FloatLiteral | CharLiteral | StringLiteral | InterpolatedString
        | 'true' | 'false' | 'null' ;
```

## Programs

See [programs and names](programs.md).

```ebnf
CompilationUnit = { TopLevel } ;
TopLevel        = NamespaceDecl | UsingDecl | ImportDecl | LinkDecl
                | StructDecl | InterfaceDecl | UnionDecl | EnumDecl | ErrorEnumDecl
                | FunctionDecl | ConstDecl | GlobalDecl | TestDecl ;

TestDecl = 'test' StringLiteral Block ;   (* 'test' is contextual: only before a string at the top level *)

NamespaceDecl = 'namespace' QualifiedName ';' ;
QualifiedName = Identifier { '.' Identifier } ;
UsingDecl     = 'using' QualifiedName ';' ;
ImportDecl    = 'using' QualifiedName 'from' StringLiteral ';' ;
LinkDecl      = 'link' StringLiteral [ ';' ] ;
```

## Types

See [types](types.md).

```ebnf
Type      = NamedType { '*' | '[' ']' } ;
NamedType = QualifiedName [ '<' TypeArg { ',' TypeArg } '>' ]
          | '(' TupleItem ',' TupleItem { ',' TupleItem } ')' ;   (* a tuple type: 2 to 7 types *)
TupleItem = Type [ Identifier ] ;   (* the value's name: (int Count, string Name) *)
TypeArg   = Type | IntegerLiteral       (* a number only for the size of Fixed<T, N> *)
          | [ 'const' ] 'ref' Type ;    (* only a parameter of Action/Func *)
```

## Declarations

See [declarations](declarations.md).

```ebnf
StructDecl  = 'struct' Identifier [ TypeParams ] [ ':' Type { ',' Type } ] { Constraint } '{' { Member } '}' ;
Member      = Field | Method | ConstDecl ;
Field       = Type Identifier ';' ;
Method      = { 'static' | 'unsafe' | 'thread' } Type Identifier [ TypeParams ] '(' [ Params ] ')' { Constraint }
              ( Block | ';' ) ;

InterfaceDecl   = 'interface' Identifier [ TypeParams ] '{' { InterfaceMethod } '}' ;
InterfaceMethod = Type Identifier '(' [ Params ] ')' ';' ;

UnionDecl = 'union' Identifier [ ':' Type { ',' Type } ] '{' Type { ',' Type } [ ',' ] '}' ;

EnumDecl      = 'enum' Identifier ':' Type '{' [ EnumMember { ',' EnumMember } [ ',' ] ] '}' ;
ErrorEnumDecl = 'error' Identifier '{' [ EnumMember { ',' EnumMember } [ ',' ] ] '}' ;
EnumMember    = Identifier [ '=' ConstantExpression ] ;

FunctionDecl = { 'unsafe' | 'thread' } Type Identifier [ TypeParams ] '(' [ Params ] ')' { Constraint } Block
             | 'extern' '"C"' Type Identifier '(' [ Params ] [ ',' '...' ] ')' ( ';' | Block ) ;
Params       = Param { ',' Param } ;
Param        = [ 'ref' | 'const' 'ref' ] Type Identifier ;

TypeParams = '<' Identifier { ',' Identifier } '>' ;
Constraint = 'where' Identifier ':' Type { ',' Type } ;

ConstDecl  = 'const' Type Identifier '=' ConstantExpression ';' ;
GlobalDecl = Type Identifier [ '=' Expression ] ';' ;

ConstantExpression = Expression ;   (* computed when the program is compiled *)
```

## Statements

See [statements](statements.md).

```ebnf
Statement = Block | ';' | LocalDecl | ConstDecl | Deconstruction | ExpressionStatement
          | IfStatement | WhileStatement | DoStatement | ForStatement | ForeachStatement | SwitchStatement
          | 'break' ';' | 'continue' ';' | 'return' [ Expression ] ';'
          | UsingStatement | UsingLocal | UnsafeStatement | UncheckedBlock ;

Block               = '{' { Statement } '}' ;
LocalDecl           = ( Type | 'var' ) Identifier [ '=' Expression ] ';' ;
Deconstruction      = DeconstructParts '=' Expression ';' ;
DeconstructParts    = 'var' '(' Identifier ',' Identifier { ',' Identifier } ')'
                    | '(' DeconstructPart ',' DeconstructPart { ',' DeconstructPart } ')' ;
DeconstructPart     = ( Type | 'var' ) Identifier | '_' | Expression ;   (* '_': the value is not used *)
ExpressionStatement = Expression ';' ;
Body                = Statement ;   (* not an if, while, do, for, foreach, switch or using (...) *)

IfStatement      = 'if' '(' Expression ')' Body [ 'else' ( IfStatement | Body ) ] ;
WhileStatement   = 'while' '(' Expression ')' Body ;
DoStatement      = 'do' Body 'while' '(' Expression ')' ';' ;
ForStatement     = 'for' '(' [ ForInit ] ';' [ Expression ] ';' [ Expression { ',' Expression } ] ')' Body ;
ForInit          = ( Type | 'var' ) Identifier [ '=' Expression ] | Expression ;
ForeachStatement = 'foreach' '(' ( ( Type | 'var' ) Identifier | DeconstructParts ) 'in' Expression [ '..' Expression ] ')' Body ;
                   (* 'start..end': the integers from start to end - 1 *)
                   (* the parts of a foreach are new variables or '_', not expressions *)

SwitchStatement = 'switch' '(' Expression ')' '{' { SwitchSection } '}' ;
SwitchSection   = CaseLabel { CaseLabel } { Statement } ;
CaseLabel       = 'case' Expression ':' | 'case' Type Identifier ':' | 'case' RelPattern ':' | 'default' ':' ;

UsingStatement  = 'using' '(' ( Type | 'var' ) Identifier '=' Expression ')' Body ;
UsingLocal      = 'using' [ Type | 'var' ] Identifier '=' Expression ';' ;
UnsafeStatement = 'unsafe' Block | 'unsafe' Statement ;
UncheckedBlock  = 'unchecked' Block ;
```

## Expressions

See [expressions](expressions.md). Each level binds tighter than the one before it.

```ebnf
Expression     = Assignment ;
Assignment     = Conditional [ AssignOp Assignment ] ;
AssignOp       = '=' | '+=' | '-=' | '*=' | '/=' | '%=' | '&=' | '|=' | '^=' | '<<=' | '>>=' | '??=' ;
Conditional    = Coalesce [ '?' Assignment ':' Assignment ] ;
Coalesce       = LogicalOr [ '??' Coalesce ] ;
LogicalOr      = LogicalAnd { '||' LogicalAnd } ;
LogicalAnd     = BitOr { '&&' BitOr } ;
BitOr          = BitXor { '|' BitXor } ;
BitXor         = BitAnd { '^' BitAnd } ;
BitAnd         = Equality { '&' Equality } ;
Equality       = Relational { ( '==' | '!=' ) Relational } ;
Relational     = Shift { ( '<' | '>' | '<=' | '>=' ) Shift | 'is' Pattern } ;
Shift          = Additive { ( '<<' | '>>' ) Additive } ;
Additive       = Multiplicative { ( '+' | '-' ) Multiplicative } ;
Multiplicative = SwitchExpr { ( '*' | '/' | '%' ) SwitchExpr } ;
SwitchExpr     = Unary { 'switch' '{' SwitchArm { ',' SwitchArm } [ ',' ] '}' } ;
SwitchArm      = ( '_' | Type Identifier | Expression | RelPattern ) '=>' Expression ;   (* the patterns of 'case' labels; '_': the rest *)

Unary = ( '-' | '+' | '!' | '~' | '*' | '&' ) Unary
      | '(' Type ')' Unary                        (* a cast *)
      | 'try' Unary
      | 'ref' Unary                               (* only as an argument *)
      | 'start' Postfix                           (* a call of a thread function *)
      | Postfix ;

Postfix = Primary { '.' Identifier [ TypeArgs ] | '->' Identifier | Arguments | '[' Index ']' | Initializer } ;
TypeArgs    = '<' TypeArg { ',' TypeArg } '>' ;
Arguments   = '(' [ Expression { ',' Expression } ] ')' ;
Index       = IndexValue | [ IndexValue ] '..' [ IndexValue ] ;
IndexValue  = [ '^' ] Expression ;
Initializer = '{' [ FieldInit { ',' FieldInit } [ ',' ] ] '}' ;
FieldInit   = Identifier '=' Expression ;

Primary = Literal
        | QualifiedName [ TypeArgs ]
        | 'this'
        | '(' Expression ')'
        | Tuple
        | Collection
        | Lambda
        | New
        | ErrorValue
        | 'sizeof' '(' Type ')'
        | 'default' '(' Type ')'
        | 'unchecked' '(' Expression ')'
        | 'embed' '(' StringLiteral ')'
        | 'embed_filenames' '(' StringLiteral ')'
        | 'embed_lines' '(' StringLiteral ')' ;

Pattern = [ 'not' ] ( Type [ Identifier ] | 'null' | 'error' [ Identifier ] ) | RelPattern
        | [ 'not' ] [ 'const' ] 'ref' Type Identifier ;   (* a union member or the value of an Optional by reference *)
RelPattern = RelAnd { 'or' RelAnd } ;
RelAnd     = RelNot { 'and' RelNot } ;
RelNot     = 'not' RelNot | '(' RelPattern ')' | [ '<' | '<=' | '>' | '>=' ] Shift ;

New = 'new' Type ( '(' ')' | Initializer | '[' Expression ']' { '[' ']' } | '[' ']' ArrayInit )
    | 'new' '(' ')'
    | 'new' Initializer ;
ArrayInit = '{' [ Expression { ',' Expression } [ ',' ] ] '}' ;

Tuple      = '(' TupleValue ',' TupleValue { ',' TupleValue } ')' ;   (* 2 to 7 values *)
TupleValue = [ Identifier ':' ] Expression ;                          (* (Count: 3, Name: "a") *)

Collection = '[' [ Element { ',' Element } [ ',' ] ] ']' ;
Element    = Expression | '..' Expression ;

ErrorValue = 'error' '(' Expression [ ',' Expression ] ')' ;

Lambda       = LambdaParams '=>' ( Expression | Block ) ;
LambdaParams = Identifier | '(' [ LambdaParam { ',' LambdaParam } | Param { ',' Param } ] ')' ;
LambdaParam  = [ [ 'const' ] 'ref' ] Identifier ;
```

**Ambiguities** are resolved like this:

* `(T)x` is a cast when `(T)` parses as a type and is followed by a name, a literal, `(`, `!`, `~`, `new`, `this`,
  `sizeof`, `embed`, `embed_filenames`, `embed_lines`, `null`, `true`, `false`, `try` or `unchecked`. Before `-`, `+`,
  `*` and `&` it is a cast only for a built-in type name or a pointer or array type: `(int)-x` is a cast, `(a) - b` a
  subtraction.
* `Name<...>` in an expression has type arguments only when they parse as types, contain no number, and are followed
  by `(`, `.`, `{`, `;`, `,` or `)`; otherwise `<` is a comparison (`a < b, c > (d)`).
* `>>` closes two type argument lists (`List<List<int>>`); in an expression it is a shift.
* A statement that starts with `Type Identifier` followed by `=` or `;` is a declaration; otherwise it is an
  expression.
* `(` starts a lambda when the parentheses are followed by `=>`; `Identifier =>` is a lambda with one parameter.
* A statement that starts with `var (` or with parentheses that contain a `,` at their top level and are followed by
  `=` is a deconstruction (`(a, b) = (b, a);`). In `foreach`, parentheses followed by `in` are a deconstruction,
  parentheses followed by a name a tuple type (`foreach ((int, int) p in pairs)`).
* `(a, b)` in an expression is a tuple; `(a)` is a parenthesized expression.
* `error(` in an expression is an error value; `error` is otherwise an ordinary name.
