%{

#include "Table_des_symboles.h"

#include <stdio.h>
#include <stdlib.h>
  
extern int yylex();
extern int yyparse();

void yyerror (char* s) {
  printf ("Erreur: %s\n",s);
  exit(0);
  }
		
 int depth=-1; // block depth
 int offset=0; // 
 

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
  struct exp_value {int label; int type;} exp_value;
}

%token <int_value> NUM
%token <float_value> DEC

%token PRG FUN VAR BIN BOUT AFF CLN DOT

%token INT FLOAT VOID

%token <string_value> ID
%token PO PF PV VIR
%token <label_value> IF ELSE WHILE

%token <label_value> AND OR NOT DIFF EQUAL SUP INF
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

void label_to_value(struct exp_value *exp){
  int l = exp->label;
  if (l != -1){
    printf("Lf%i: LOADI(0);\n", l);
    printf("GOTO(end%i);\n", l);
    printf("Lt%i: LOADI(1);\n", l);
    printf("end%i: NOP;\n", l);
    exp->label = -1;
  }
}

  
  %}


%start prog  

// liste de tous les non terminaux dont vous voulez manipuler l'attribut
%type <type_value> type typename
%type <string_value> fun_head
%type <exp_value> exp;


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

opt_vars : var decl_list
|
;

var: VAR   { depth ++; printf("SAVEBP;\n"); }   // ici on entre dans des declarations de variables
;

decl_list : decl_list decl   {} 
| decl                       {}
;

decl: ID CLN type PV             {set_symbol_attribute(string_to_sid($1), make_symbol_attribute($3, offset++, depth)); printf("LOADI(0);\n");}
;

type
: typename                     {$$ = $1;}
;

typename
: INT                          {$$=INT;}
| FLOAT                        {$$=FLOAT;}
| VOID                         {$$=VOID;}
;


// III. Déclarations de functions

opt_funs : opt_funs function
| {printf("/* (Optionnal) functions' target PCode */\n\n");}
;

function : fun_head fun_body {}
;

fun_head : fun fun_name opt_arg CLN type {}
;

fun:FUN

fun_name : ID
;

opt_arg : PO arg_list PF
| ;

arg_list : arg vir arg_list
	   // récursion droite pour numéroter les paramètres du dernier au premier
| arg

arg : ID CLN type              {}
;

vir : VIR                      {}
;

fun_body : opt_vars BIN inst_list BOUT PV    {}
;

// IV. Instructions


inst_list: inst_list inst PV   {} 
| inst PV                      {}
;

     // chaque instruction se termine par ";" contrairement au langage C

inst:
opt_vars block_begin inst_list block_end   {}
| aff                         {}
| ret                         {}
| cond                        {}
| loop                        {}
;

// Entrée et sortie explicite d'un bloc

block_begin : BIN
;
// entrée dans un sous-bloc

block_end : BOUT    { depth --; printf("RESTOREBP;\n"); }
;
// sortie d'un sous-bloc


// IV.1 Affectations

aff : ID AFF exp               {attribute a = get_symbol_attribute(string_to_sid($1));
                if ($3.type == FLOAT && a->type == INT) {fprintf(stderr, "Cast interdit\n"); exit(1);};
                if ($3.type == INT && a->type == FLOAT) printf("I2F2;\n");
                printf("LOADBP;\n"); for (int i=0; i< depth - a->depth; i++) printf("LOAD;\n"); printf("SHIFT(%d);\nSTORE;\n", a->offset);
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

bool_cond : PO exp PF         { if ($2.label == -1) { $$ = make_etiquette(); printf("IFN(Lf%i);\n", $$); } else { $$ = $2.label; printf("Lt%i: ", $$); } }
;

if : IF                       { }
;

else : ELSE                   { printf("GOTO(end%i);\nLf%i: ", $<label_value>-1, $<label_value>-1); }
;

// IV.3. Iterations

%type <label_value> while while_cond;

loop : while while_cond inst  { printf("GOTO(test%i);\n", $1); if ($2 != -1) { printf("Lf%i: ", $2); } printf("end%i: NOP;", $1); } // ici j'avais d'abord mis une condition sur ($2 == -1) pour soit écrire seulement end%i ou bien seulement Lf%i mais on sait jamais si on doit utiliser le end%i autant l'avoir dans tous les cas
;

while_cond : PO exp PF        { if ($2.label == -1) { $$ = -1; printf("IFN(end%i);\n", $<label_value>0); } else { $$ = $2.label; printf("Lt%i: ", $$); } }

while : WHILE                 { $$ = make_etiquette(); printf("test%i: ", $$); }
;

// IV.4. Valeur

ret : exp { label_to_value(&$1); if ($1.type == FLOAT) printf("print_top_stack_float();\n");
                  else             printf("print_top_stack_int();\n"); }
;


%type <label_value> orl andl;
// V. Expressions
exp
// V.1 Exp. arithmetiques
: MOINS exp %prec UNA         { $$.type = $2.type; $$.label = -1; if ($2.type == INT) printf("MINUSI;\n"); else printf("MINUSF;\n"); }
         // -x + y lue comme (- x) + y  et pas - (x + y)
| exp PLUS exp                { label_to_value(&($1)); label_to_value(&($3)); $$.type = type_check($1.type, $3.type); $$.label = -1; if ($$.type == FLOAT) printf("ADDF;\n"); else printf("ADDI;\n"); }
| exp MOINS exp               { label_to_value(&($1)); label_to_value(&($3)); $$.type = type_check($1.type, $3.type); $$.label = -1; if ($$.type == FLOAT) printf("SUBF;\n"); else printf("SUBI;\n"); }
| exp STAR exp                { label_to_value(&($1)); label_to_value(&($3)); $$.type = type_check($1.type, $3.type); $$.label = -1; if ($$.type == FLOAT) printf("MULTF;\n"); else printf("MULTI;\n"); }
| exp DIV exp                 { label_to_value(&($1)); label_to_value(&($3)); $$.type = type_check($1.type, $3.type); $$.label = -1; if ($$.type == FLOAT) printf("DIVF;\n"); else printf("DIVI;\n"); }
| PO exp PF                   { $$.type = $2.type; $$.label = $2.label; }
| ID                          { attribute a = get_symbol_attribute(string_to_sid($1)); $$.type = a->type; $$.label = -1; printf("LOADBP;\n");for (int i = 0; i< depth - a->depth ; i++) printf("LOAD;\n"); printf("SHIFT(%d);\n", a->offset); printf("LOAD;\n");  }
| app                         { }
| NUM                         { $$.type = INT; $$.label = -1; printf("LOADI(%d);\n", $1); }
| DEC                         { $$.type = FLOAT; $$.label = -1; printf("LOADF(%f);\n", $1); }


// V.2. Booléens

| NOT exp %prec UNA           { $$.type = INT; if ($2.label == -1) { $$.label = -1;  } else { $$.label = make_etiquette(); printf("Lt%i: GOTO(Lf%i);\nLf%i: GOTO(Lt%i);\n", $2.label, $$.label, $2.label, $$.label); } }
| exp INF exp                 { $$.type = INT; $$.label = -1; if (type_check($1.type, $3.type) == FLOAT) printf("LTF;\n"); else printf("LTI;\n"); }
| exp SUP exp                 { $$.type = INT; $$.label = -1; if (type_check($1.type, $3.type) == FLOAT) printf("GTF;\n"); else printf("GTI;\n"); }
| exp EQUAL exp               { $$.type = INT; $$.label = -1; if (type_check($1.type, $3.type) == FLOAT) printf("EQF;\n"); else printf("EQI;\n"); }
| exp DIFF exp                { $$.type = INT; $$.label = -1; if (type_check($1.type, $3.type) == FLOAT) printf("NEQF;\n"); else printf("NEQI;\n"); }
| exp andl exp    %prec AND            { $$.type = INT; $$.label = $2; if ($3.label == -1) { printf("IFT(Lt%i);\nGOTO(Lf%i);\n", $$.label, $$.label); } else { printf("Lt%i: GOTO(Lt%i);\nLf%i: GOTO(Lf%i);\n", $3.label, $$.label, $3.label, $$.label); }  }
| exp orl exp     %prec OR             { $$.type = INT; $$.label = $2; if ($3.label == -1) { printf("IFT(Lt%i);\nGOTO(Lf%i);\n", $$.label, $$.label); } else { printf("Lt%i: GOTO(Lt%i);\nLf%i: GOTO(Lf%i);\n", $3.label, $$.label, $3.label, $$.label); } }

;

andl : AND { $$ = make_etiquette(); if ($<exp_value>0.label == -1) { printf("IFN(Lf%i);\n", $$); } else { printf("Lf%i: GOTO(Lf%i);\n", $<exp_value>0.label, $$); printf("Lt%i: ", $<exp_value>0.label); } }
;
orl : OR { $$ = make_etiquette(); if ($<exp_value>0.label == -1) { printf("IFT(Lt%i);\n", $$); } else { printf("Lt%i: GOTO(Lt%i);\n", $<exp_value>0.label, $$); printf("Lf%i: ", $<exp_value>0.label); } }
;

// V.3 Applications de fonctions


app : fid PO args PF          {}
;

fid : ID                      {}

args :  arglist               {}
|                             {}
;

arglist : arglist VIR exp     {} // récursion gauche pour empiler les arguements de la fonction de gauche à droite
| exp                         {}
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

