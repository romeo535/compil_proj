%{

#include "Table_des_symboles.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
  
extern int yylex();
extern int yyparse();

void yyerror (char* s) {
  printf ("Erreur: %s\n",s);
  exit(0);
  }
		
 int depth=0; // block depth
 int offset=0; // block offset
 

  char * start_main=  
"int main() {\n\
/* Starting (main) program target PCode */\n";
    
  char * end_main=  
"\n\
/* Stoping (main) program target PCode */\n\
return stack[sp-1].int_value;\n\
}\n";  



 
%}

%union { 
  struct ATTRIBUTE * symbol_value;
  char * string_value;
  int int_value;
  float float_value;
  int type_value;
  int label_value;
  int offset_value;
}

%token <int_value> NUM
%token <float_value> DEC

%token PRG FUN VAR BIN BOUT AFF CLN DOT

%token INT FLOAT VOID

%token <string_value> ID
%token PO PF PV VIR
%token <label_value> IF ELSE WHILE

%token <label_value> AND OR NOT DIFF EQUAL SUP INF
%token TRUE FALSE
%token PLUS MOINS STAR DIV
%token ARR

%nonassoc IFX
%left OR                       // higher priority on ||
%left AND                      // higher priority on &&
%left DIFF EQUAL SUP INF       // higher priority on comparison
%left PLUS MOINS               // higher priority on + - 
%left STAR DIV                 // higher priority on * /
%left DOT ARR                  // higher priority on . and -> 
%nonassoc UNA                  // highest priority on unary operator
%nonassoc ELSE


%{
char * type2string (int c) {
  switch (c)
    {
    case INT:
      return("int");
    case FLOAT:
      return("float");
    case VOID:
      return("void");
    default:
      return("type error");
    }  
};

int make_etiquette(){
  static int n=0;
  return ++n;
}


int type_check (int type1, int type2) {
  if (type1 == INT) {
    if (type2 == INT) {
      return INT;
    }
    else {
      printf("I2F1;\n"); //Conversion du $1 d'int à float
      return FLOAT;
    }
  }
  else {
    if (type2 == INT) {
      printf("I2F2;\n"); //Conversion du $3 d'int à float
      return FLOAT;
    }
    else {
      return FLOAT;
    }
  }
}

// return label correspondant si c'est une exp évaluée ou exp bool
int value_exp_check(int type_label){
  if (type_label == INT || type_label == FLOAT) { 
    int l = make_etiquette(); 
    printf("IFN(Lf%i);\nGOTO(Lt%i);\n", l, l);
    return l;
  } 
  else {
    return type_label;
  }
}

void convert_type(int type_stored, int type_new){
  if (type_new == FLOAT && type_stored == INT) {fprintf(stderr, "Cast interdit\n"); exit(1);};
  if (type_new == INT && type_stored == FLOAT) printf("I2F2;\n");
}


  %}


%start prog  

// liste de tous les non terminaux dont vous voulez manipuler l'attribut
%type <type_value> type typename
%type <type_value> exp


 /* Attention, la rêgle de calcul par défaut $$=$1 
    peut créer des demandes/erreurs de type d'attribut */

%%

 // I. Programme (top level)

prog : prog_head prog_body;

prog_head : PRG ID PV
;

prog_body : opt_funs
            {printf("%s\n",start_main);}
            opt_vars
	    BIN inst_list BOUT DOT
	    {printf("%s\n",end_main);}
            
;


// II. Declarations de variables

opt_vars : var decl_list { }
| {}
;

var: VAR   {}   // ici on entre dans des declarations de variables
;

decl_list : decl_list decl   {} 
| decl                       {}
;

decl: ID CLN type PV             { set_symbol_attribute(string_to_sid($1), make_symbol_attribute($3, offset, depth)); offset++; printf("LOADI(0);\n"); }
;

type
: typename                     {$$ = $1;}
;

typename
: INT                          {$$=INT;}
| FLOAT                        {$$=FLOAT;}
| VOID                         {$$=VOID;}
;

%type <symbol_value> arg_list opt_arg arg;
%type <string_value> fun_head fun_name;

// III. Déclarations de functions

opt_funs : opt_funs function { }
| {printf("/* (Optionnal) functions' target PCode */\n\n");}
;

function : fun_head fun_body { get_symbol_attribute(string_to_sid($1))->depth--; remove_local_symbol(depth); depth--; printf("}\n");}
;

fun_head : fun fun_name { $<symbol_value>$ = set_symbol_attribute($2, new_attribute()); } opt_arg CLN type { $$=$2; $4->type = $6; memcpy($<symbol_value>3, $4, sizeof(struct ATTRIBUTE)); free($4); }
;

fun:FUN { ++depth; }
fun_name : ID {$$=$1;}
;

opt_arg : PO arg_list PF    {$$ = $2;}
| {$$ = new_attribute(); $$->nb_arg=0; $$->depth = depth; };

arg_list : arg vir arg_list     { $$ = $3; $$->type_args[$$->nb_arg++]=$1->type; $1->offset = -$$->nb_arg; }
	   // récursion droite pour numéroter les paramètres du dernier au premier
| arg { $$ = new_attribute(); $$->depth = depth; $$->nb_arg = 1; $$->type_args[$$->nb_arg - 1] = $1->type; $1->offset=-$$->nb_arg; }

arg : ID CLN type              {  $$ = set_symbol_attribute(string_to_sid($1), make_symbol_attribute($3, -1, depth)); }  // à chaque fois qu'on rencontre un nouvel argument, on lui crée un attribut comme pour la déclaration de variable
;

vir : VIR                      {}
;

fun_body : opt_funs { printf("void %s(){\n", $<string_value>0); } opt_vars BIN inst_list BOUT PV    {}
;

// IV. Instructions


inst_list: inst_list inst PV   {} 
| inst PV                      {}
;

     // chaque instruction se termine par ";" contrairement au langage C

inst:
frame_open opt_vars block_begin inst_list block_end   {}
| aff                         {}
| ret                         {}
| cond                        {}
| loop                        {}
;

// Entrée et sortie explicite d'un bloc
frame_open: { ++depth; printf("SAVEBP;\n"); offset=1; }
;

block_begin : BIN {}
;
// entrée dans un sous-bloc

block_end : BOUT    { printf("RESTOREBP;\n"); remove_local_symbol(depth); depth--; }
;
// sortie d'un sous-bloc


// IV.1 Affectations

aff : ID AFF exp               {attribute a = get_symbol_attribute(string_to_sid($1));
                convert_type(a->type, $3); printf("LOADBP;\n"); for (int i=0; i < depth - a->depth; i++) printf("LOAD;\n"); if (a->nb_arg>=0) {printf("SHIFT(%d);\nSTORE;\n", -a->nb_arg-1); }
                else {printf("SHIFT(%d);\nSTORE;\n", a->offset);}
}
;

// IV.2. Conditionelles
//           N.B. ces rêgles génèrent un conflit déclage reduction
//           qui est résolu comme on le souhaite par un décalage (shift)
//           avec ELSE en entrée (voir y.output)

%type <label_value> bool_cond;
cond :
if bool_cond inst elsop       {  printf("NOP;\n"); }
;

elsop : else inst              { printf("end%i: ", $<label_value>-1); }
|                  %prec IFX   { printf("Lf%i: ", $<label_value>-1); } // juste un "truc" pour éviter le message de conflit shift / reduce
;

bool_cond : PO exp PF         { $$ = value_exp_check($2); printf("Lt%i: ", $$); }
;

if : IF                       { }
;

else : ELSE                   { printf("GOTO(end%i);\nLf%i: ", $<label_value>-1, $<label_value>-1); }
;

// IV.3. Iterations

%type <label_value> while while_cond;

loop : while while_cond inst  { printf("GOTO(test%i);\n", $1); printf("Lf%i: ", $2); } 
;

while_cond : PO exp PF        { $$ = value_exp_check($2); printf("Lt%i: ", $$); }

while : WHILE                 { $$ = make_etiquette(); printf("test%i: ", $$); }
;

// IV.4. Valeur

// Pour afficher chaque calcul
ret : exp { if ($1 == FLOAT) printf("print_top_stack_float();\n");
                  else             printf("print_top_stack_int();\n"); }
;


%type <label_value> orl andl;
%type <type_value> app;

// V. Expressions
exp
// V.1 Exp. arithmetiques
: MOINS exp %prec UNA         { $$ = $2; if ($2 == INT) printf("MINUSI;\n"); else printf("MINUSF;\n"); }
         // -x + y lue comme (- x) + y  et pas - (x + y)
| exp PLUS exp                {  $$ = type_check($1, $3); if ($$ == FLOAT) printf("ADDF;\n"); else printf("ADDI;\n"); }
| exp MOINS exp               {  $$ = type_check($1, $3); if ($$ == FLOAT) printf("SUBF;\n"); else printf("SUBI;\n"); }
| exp STAR exp                {  $$ = type_check($1, $3); if ($$ == FLOAT) printf("MULTF;\n"); else printf("MULTI;\n"); }
| exp DIV exp                 {  $$ = type_check($1, $3); if ($$ == FLOAT) printf("DIVF;\n"); else printf("DIVI;\n"); }
| PO exp PF                   {  $$ = $2; }
| ID                          { attribute a = get_symbol_attribute(string_to_sid($1)); $$ = a->type; printf("LOADBP;\n");for (int i = 0; i< depth - a->depth ; i++) printf("LOAD;\n"); printf("SHIFT(%d);\n", a->offset); printf("LOAD;\n");  }
| app                         { $$ = $1; }
| NUM                         { $$ = INT; printf("LOADI(%d);\n", $1); }
| DEC                         { $$ = FLOAT; printf("LOADF(%f);\n", $1); }

// V.2. Booléens

| NOT exp %prec UNA           { int l = value_exp_check($2); $$ = make_etiquette(); printf("Lt%i: GOTO(Lf%i);\nLf%i: GOTO(Lt%i);\n", l, $$, l, $$); } 
| exp INF exp            { $$ = make_etiquette(); if (type_check($1, $3) == FLOAT) printf("LTF;\n"); else printf("LTI;\n"); printf("IFN(Lf%i);\nGOTO(Lt%i);\n", $$, $$); }
| exp SUP exp                { $$ = make_etiquette(); if (type_check($1, $3) == FLOAT) printf("GTF;\n"); else printf("GTI;\n"); printf("IFN(Lf%i);\nGOTO(Lt%i);\n", $$, $$); }
| exp EQUAL exp               { $$ = make_etiquette(); if (type_check($1, $3) == FLOAT) printf("EQF;\n"); else printf("EQI;\n"); printf("IFN(Lf%i);\nGOTO(Lt%i);\n", $$, $$); }
| exp DIFF exp                { $$ = make_etiquette(); if (type_check($1, $3) == FLOAT) printf("NEQF;\n"); else printf("NEQI;\n"); printf("IFN(Lf%i);\nGOTO(Lt%i);\n", $$, $$); }
| exp andl exp    %prec AND            { int l = value_exp_check($3); $$ = $2; printf("Lt%i: GOTO(Lt%i);\nLf%i: GOTO(Lf%i);\n", l, $$, l, $$); }  
| exp orl exp     %prec OR             { int l = value_exp_check($3); $$ = $2; printf("Lt%i: GOTO(Lt%i);\nLf%i: GOTO(Lf%i);\n", l, $$, l, $$); } 
;



andl : AND { int l = value_exp_check($<label_value>0); $$ = make_etiquette(); printf("Lf%i: GOTO(Lf%i);\nLt%i: ", l, $$, l); }
;
orl : OR { int l = value_exp_check($<label_value>0); $$ = make_etiquette(); printf("Lt%i: GOTO(Lt%i);\nLf%i: ", l, $$, l); } 
;

%type <string_value> fid;
%type <int_value> arglist args;
// V.3 Applications de fonctions

app : fid { $<symbol_value>$ = get_symbol_attribute(string_to_sid($1)); } PO args PF          { if ($4 != $<symbol_value>2->nb_arg) {fprintf(stderr, "Pas le bon nombre d'argument\n"); exit(1);} $$=$<symbol_value>2->type; printf("SAVEBP;\nCALL(%s);\nRESTOREBP;\nDROP(%i);\n", $1, $<symbol_value>2->nb_arg); }
;

fid : ID                      { $$ = $1; printf("LOADI(0);\n"); }

args :  arglist               {$$=$1;}
|                             {$$=0;}
;

arglist : arglist VIR exp     { attribute fun = $<symbol_value>-1; convert_type(fun->type_args[fun->nb_arg - $1 - 1], $3); $$=$1+1; } // récursion gauche pour empiler les arguements de la fonction de gauche à droite
| exp                         { $$=1; attribute fun = $<symbol_value>-1; convert_type(fun->type_args[fun->nb_arg - 1], $1); }
;



%% 
int main () {

  /* Ici on peut ouvrir le fichier source, avec les messages 
     d'erreur usuel si besoin, et rediriger l'entrée standard 
     sur ce fichier pour lancer dessus la compilation.
  */
  
  
printf("#include \"PCode.h\"\n\n");
    	 
return yyparse ();

} 

