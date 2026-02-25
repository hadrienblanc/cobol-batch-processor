COBC = cobc
SRC = src/batch_processor.cbl
COPYDIR = src/copybooks
BIN = batch_processor
OUTDIR = output

.PHONY: all build run test clean

all: build run

build:
	$(COBC) -x -I $(COPYDIR) -o $(BIN) $(SRC)

run: build
	@mkdir -p $(OUTDIR)
	./$(BIN)

test: build
	@mkdir -p $(OUTDIR)
	bash test.sh

clean:
	rm -f $(BIN)
	rm -f $(OUTDIR)/*.dat $(OUTDIR)/*.txt
